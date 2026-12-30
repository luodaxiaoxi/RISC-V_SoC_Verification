//-----------------------------------------------------------------------------
// Module : gpt_apb
// File   : gpt_apb.v
// Brief  : General Purpose Timer (GPT) with APB3 slave interface, 4 channels
// Version: 1.0
// Source : Timer_IP_Spec.md V1.0 Draft Rev.1 (Frozen Baseline)
//-----------------------------------------------------------------------------

module gpt_apb #(
    parameter COUNTER_WIDTH       = 32,
    parameter PENDING_COUNT_WIDTH = 4,
    parameter TIMER_CHANNEL_NUM   = 4
) (
    input  wire                          pclk,
    input  wire                          presetn,

    // APB3 slave
    input  wire                          psel,
    input  wire                          penable,
    input  wire                          pwrite,
    input  wire  [7:0]                   paddr,
    input  wire  [31:0]                  pwdata,
    output wire  [31:0]                  prdata,
    output wire                          pready,
    output wire                          pslverr,

    // Per-channel interrupt
    output wire  [TIMER_CHANNEL_NUM-1:0] irq
);

    //-------------------------------------------------------------------------
    // Local parameters
    //-------------------------------------------------------------------------
    localparam [5:0] OFF_CTRL      = 6'h00;
    localparam [5:0] OFF_STATUS    = 6'h04;
    localparam [5:0] OFF_SHADOW_L  = 6'h08;
    localparam [5:0] OFF_SHADOW_H  = 6'h0C;
    localparam [5:0] OFF_ACTIVE_L  = 6'h10;
    localparam [5:0] OFF_ACTIVE_H  = 6'h14;
    localparam [5:0] OFF_COUNTER_L = 6'h18;
    localparam [5:0] OFF_COUNTER_H = 6'h1C;
    localparam [5:0] OFF_INT_EN    = 6'h20;
    localparam [5:0] OFF_PENDING   = 6'h24;
    localparam [5:0] OFF_PEND_ACK  = 6'h28;
    localparam [5:0] OFF_ERR_STAT  = 6'h2C;
    localparam [5:0] OFF_ERR_CLR   = 6'h30;
    localparam [5:0] OFF_COMMIT    = 6'h34;
    localparam [5:0] OFF_SNAPSHOT  = 6'h38;

    // COUNTER_WIDTH masks (use right-shift to avoid left-shift overflow)
    localparam [63:0] COUNTER_MASK = {64{1'b1}} >> (64 - COUNTER_WIDTH);
    localparam [31:0] LOW_MASK     = (COUNTER_WIDTH >= 32) ? 32'hFFFF_FFFF :
                                     (32'hFFFF_FFFF >> (32 - COUNTER_WIDTH));
    localparam [31:0] HIGH_MASK    = (COUNTER_WIDTH >= 64) ? 32'hFFFF_FFFF :
                                     (COUNTER_WIDTH >  32) ? (32'hFFFF_FFFF >> (64 - COUNTER_WIDTH)) :
                                     32'h0;

    localparam [PENDING_COUNT_WIDTH-1:0] PENDING_MAX = {PENDING_COUNT_WIDTH{1'b1}};

    //-------------------------------------------------------------------------
    // APB defaults
    //-------------------------------------------------------------------------
    assign pready  = 1'b1;
    assign pslverr = 1'b0;

    //-------------------------------------------------------------------------
    // Per-channel prdata collection
    //-------------------------------------------------------------------------
    wire [TIMER_CHANNEL_NUM*32-1:0] ch_prdata;

    //-------------------------------------------------------------------------
    // Per-channel generate
    //-------------------------------------------------------------------------
    genvar ch;
    generate
        for (ch = 0; ch < TIMER_CHANNEL_NUM; ch = ch + 1) begin : gen_ch

            localparam [1:0] CH_ID = ch;

            // ---------------- APB decode ----------------
            wire ch_sel = psel && (paddr[7:6] == CH_ID);
            wire ch_wr  = ch_sel && penable &&  pwrite;

            wire wr_ctrl      = ch_wr && (paddr[5:0] == OFF_CTRL);
            wire wr_shadow_l  = ch_wr && (paddr[5:0] == OFF_SHADOW_L);
            wire wr_shadow_h  = ch_wr && (paddr[5:0] == OFF_SHADOW_H);
            wire wr_int_en    = ch_wr && (paddr[5:0] == OFF_INT_EN);
            wire wr_pend_ack  = ch_wr && (paddr[5:0] == OFF_PEND_ACK)  && pwdata[0];
            wire wr_err_clr   = ch_wr && (paddr[5:0] == OFF_ERR_CLR);
            wire wr_commit    = ch_wr && (paddr[5:0] == OFF_COMMIT)    && pwdata[0];
            wire wr_snapshot  = ch_wr && (paddr[5:0] == OFF_SNAPSHOT)  && pwdata[0];

            wire sw_disable   = wr_ctrl && !pwdata[0];
            wire sw_enable    = wr_ctrl &&  pwdata[0];
            wire sw_mode_new  = pwdata[1];

            // ---------------- Register storage ----------------
            reg                          enable_q;
            reg                          mode_q;
            reg                          int_en_q;
            reg  [31:0]                  shadow_l_q;
            reg  [31:0]                  shadow_h_q;
            reg  [63:0]                  active_reload_q;
            reg  [63:0]                  pending_reload_q;
            reg                          reload_pending_q;
            reg  [63:0]                  counter_q;
            reg  [63:0]                  snapshot_data_q;
            reg                          snap_valid_q;
            reg  [PENDING_COUNT_WIDTH-1:0] pending_cnt_q;
            reg  [PENDING_COUNT_WIDTH-1:0] pending_cnt_d;
            reg                          err_pend_ovf_q;
            reg                          err_cfg_q;
            reg                          err_rel_q;

            // ---------------- Combinational helpers ----------------
            wire [63:0] shadow_value = ({shadow_h_q, shadow_l_q}) & COUNTER_MASK;
            wire        shadow_valid = (shadow_value != 64'h0);

            wire        counter_at_one = (counter_q == 64'h1);
            wire        event_now      = enable_q && counter_at_one;

            wire        sw_start       = sw_enable && !enable_q;
            wire        start_with_active  = sw_start && !reload_pending_q && (active_reload_q != 64'h0);
            wire        start_with_pending = sw_start &&  reload_pending_q && (pending_reload_q != 64'h0);
            wire        start_valid        = start_with_active || start_with_pending;
            wire        start_invalid      = sw_start && !start_valid;

            wire        commit_in_disabled = wr_commit && !enable_q;
            wire        commit_in_running  = wr_commit &&  enable_q;
            wire        commit_disabled_valid = commit_in_disabled && shadow_valid;
            wire        commit_running_valid  = commit_in_running  && shadow_valid;
            wire        commit_invalid        = wr_commit && !shadow_valid;

            wire        mode_change_running = sw_enable && enable_q && (sw_mode_new != mode_q);
            wire        cfg_err_set         = mode_change_running;
            wire        rel_err_set         = commit_invalid || start_invalid;

            wire        ack_effective  = wr_pend_ack && (pending_cnt_q != 0);
            wire        pend_ovf_set   = event_now && (pending_cnt_q == PENDING_MAX) && !ack_effective;

            wire [63:0] start_load_value = reload_pending_q ? pending_reload_q : active_reload_q;
            wire [63:0] event_load_value = reload_pending_q ? pending_reload_q : active_reload_q;

            wire [63:0] counter_read_val = snap_valid_q ? snapshot_data_q : counter_q;

            wire [31:0] pending_cnt_32 = pending_cnt_q;  // Verilog zero-extends

            // ---------------- Pending counter next-value (comb) ----------------
            always @(*) begin
                pending_cnt_d = pending_cnt_q;
                case ({event_now, ack_effective})
                    2'b00: pending_cnt_d = pending_cnt_q;
                    2'b01: pending_cnt_d = pending_cnt_q - 1'b1;
                    2'b10: pending_cnt_d = (pending_cnt_q == PENDING_MAX) ? pending_cnt_q : (pending_cnt_q + 1'b1);
                    2'b11: pending_cnt_d = (pending_cnt_q == 0) ? {{(PENDING_COUNT_WIDTH-1){1'b0}}, 1'b1} : pending_cnt_q;
                    default: pending_cnt_d = pending_cnt_q;
                endcase
            end

            // ---------------- Sequential: ENABLE ----------------
            // Priority (7.1): SW Disable > One-shot Complete > SW Enable
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    enable_q <= 1'b0;
                else if (sw_disable)
                    enable_q <= 1'b0;
                else if (event_now && !mode_q)
                    enable_q <= 1'b0;
                else if (sw_start && start_valid)
                    enable_q <= 1'b1;
            end

            // ---------------- Sequential: MODE ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    mode_q <= 1'b0;
                else if (wr_ctrl) begin
                    if (sw_disable)
                        mode_q <= sw_mode_new;
                    else if (sw_enable) begin
                        if (enable_q && (sw_mode_new != mode_q))
                            mode_q <= mode_q;              // ignored, CFG_ERR set
                        else if (!enable_q)
                            mode_q <= sw_mode_new;         // allowed when disabled
                    end
                end
            end

            // ---------------- Sequential: INT_EN ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    int_en_q <= 1'b0;
                else if (wr_int_en)
                    int_en_q <= pwdata[0];
            end

            // ---------------- Sequential: SHADOW_L ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    shadow_l_q <= 32'h0;
                else if (wr_shadow_l)
                    shadow_l_q <= pwdata;
            end

            // ---------------- Sequential: SHADOW_H ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    shadow_h_q <= 32'h0;
                else if (wr_shadow_h && (COUNTER_WIDTH > 32))
                    shadow_h_q <= pwdata;
            end

            // ---------------- Sequential: ACTIVE_RELOAD ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    active_reload_q <= 64'h0;
                else if (commit_disabled_valid)
                    active_reload_q <= shadow_value;
                else if (event_now && reload_pending_q)
                    active_reload_q <= pending_reload_q;
                else if (sw_start && reload_pending_q)
                    active_reload_q <= pending_reload_q;
            end

            // ---------------- Sequential: PENDING_RELOAD ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    pending_reload_q <= 64'h0;
                else if (commit_running_valid)
                    pending_reload_q <= shadow_value;
            end

            // ---------------- Sequential: RELOAD_PENDING ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    reload_pending_q <= 1'b0;
                else if (commit_running_valid)
                    reload_pending_q <= 1'b1;
                else if (event_now && reload_pending_q && !commit_running_valid)
                    reload_pending_q <= 1'b0;
                else if (sw_start && reload_pending_q)
                    reload_pending_q <= 1'b0;
            end

            // ---------------- Sequential: COUNTER ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    counter_q <= 64'h0;
                else if (sw_disable)
                    counter_q <= 64'h0;
                else if (event_now && !mode_q)
                    counter_q <= 64'h0;                    // one-shot complete
                else if (!enable_q)
                    counter_q <= 64'h0;
                else if (sw_start && start_valid)
                    counter_q <= start_load_value;
                else if (event_now)
                    counter_q <= event_load_value;
                else
                    counter_q <= counter_q - 64'h1;
            end

            // ---------------- Sequential: SNAPSHOT_DATA ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    snapshot_data_q <= 64'h0;
                else if (wr_snapshot)
                    snapshot_data_q <= counter_q;
            end

            // ---------------- Sequential: SNAP_VALID ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    snap_valid_q <= 1'b0;
                else if (wr_snapshot)
                    snap_valid_q <= 1'b1;
            end

            // ---------------- Sequential: PENDING_CNT ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    pending_cnt_q <= {PENDING_COUNT_WIDTH{1'b0}};
                else
                    pending_cnt_q <= pending_cnt_d;
            end

            // ---------------- Sequential: ERR_PEND_OVF ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    err_pend_ovf_q <= 1'b0;
                else if (pend_ovf_set)
                    err_pend_ovf_q <= 1'b1;
                else if (wr_err_clr && pwdata[2])
                    err_pend_ovf_q <= 1'b0;
            end

            // ---------------- Sequential: ERR_CFG ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    err_cfg_q <= 1'b0;
                else if (cfg_err_set)
                    err_cfg_q <= 1'b1;
                else if (wr_err_clr && pwdata[1])
                    err_cfg_q <= 1'b0;
            end

            // ---------------- Sequential: ERR_REL ----------------
            always @(posedge pclk or negedge presetn) begin
                if (!presetn)
                    err_rel_q <= 1'b0;
                else if (rel_err_set)
                    err_rel_q <= 1'b1;
                else if (wr_err_clr && pwdata[0])
                    err_rel_q <= 1'b0;
            end

            // ---------------- IRQ ----------------
            assign irq[ch] = (pending_cnt_q != {PENDING_COUNT_WIDTH{1'b0}}) && int_en_q;

            // ---------------- Read data mux ----------------
            reg [31:0] prdata_ch;
            always @(*) begin
                prdata_ch = 32'h0;
                if (ch_sel && !pwrite) begin
                    case (paddr[5:0])
                        OFF_CTRL:      prdata_ch = {30'b0, mode_q, enable_q};
                        OFF_STATUS:    prdata_ch = {29'b0, reload_pending_q, snap_valid_q, enable_q};
                        OFF_SHADOW_L:  prdata_ch = shadow_value[31:0];
                        OFF_SHADOW_H:  prdata_ch = shadow_value[63:32];
                        OFF_ACTIVE_L:  prdata_ch = active_reload_q[31:0];
                        OFF_ACTIVE_H:  prdata_ch = active_reload_q[63:32];
                        OFF_COUNTER_L: prdata_ch = counter_read_val[31:0];
                        OFF_COUNTER_H: prdata_ch = counter_read_val[63:32];
                        OFF_INT_EN:    prdata_ch = {31'b0, int_en_q};
                        OFF_PENDING:   prdata_ch = pending_cnt_32;
                        OFF_ERR_STAT:  prdata_ch = {29'b0, err_pend_ovf_q, err_cfg_q, err_rel_q};
                        default:       prdata_ch = 32'h0;
                    endcase
                end
            end

            assign ch_prdata[ch*32 +: 32] = prdata_ch;

        end
    endgenerate

    //-------------------------------------------------------------------------
    // Top-level read data mux (TIMER_CHANNEL_NUM fixed at 4)
    //-------------------------------------------------------------------------
    reg [31:0] prdata_r;
    always @(*) begin
        prdata_r = 32'h0;
        if (psel && !pwrite) begin
            case (paddr[7:6])
                2'b00:   prdata_r = ch_prdata[0*32 +: 32];
                2'b01:   prdata_r = ch_prdata[1*32 +: 32];
                2'b10:   prdata_r = ch_prdata[2*32 +: 32];
                2'b11:   prdata_r = ch_prdata[3*32 +: 32];
                default: prdata_r = 32'h0;
            endcase
        end
    end
    assign prdata = prdata_r;

endmodule