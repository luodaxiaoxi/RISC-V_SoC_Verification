# Build the minimal SoC firmware (C + crt0) -> inst.pat / data.pat
PROJECT_ROOT ?= $(abspath ..)
TOOL_EXTENSION ?= /home/ICer/c910_toolchain/bin

CC      := $(TOOL_EXTENSION)/riscv64-unknown-elf-gcc
OBJDUMP := $(TOOL_EXTENSION)/riscv64-unknown-elf-objdump
OBJCOPY := $(TOOL_EXTENSION)/riscv64-unknown-elf-objcopy
CONVERT := $(PROJECT_ROOT)/tools/Srec2vmem

BUILD   := build
TARGET  := test_min

FLAG_MARCH := -march=rv64imafdcxtheadc -mtune=c910 -mabi=lp64d
CFLAGS     := $(FLAG_MARCH) -c -O2 --specs=nano.specs
LINKFLAGS  := -Tlinker.lcf -nostartfiles $(FLAG_MARCH)
LINKLIBS   := -lc -lgcc

all: $(BUILD)/inst.pat $(BUILD)/data.pat

# Stage sources in $(BUILD) so the toolchain wrapper's T-Head CSR rewriting
# applies to the copied sources in the current directory.
$(BUILD)/stamp: src/crt0.s src/core_init.h src/core_lsu.s src/linker.lcf test_min.c
	@mkdir -p $(BUILD)
	@cp src/crt0.s src/core_init.h src/core_lsu.s src/linker.lcf $(BUILD)/
	@cp test_min.c $(BUILD)/
	@touch $@

$(BUILD)/inst.pat: $(BUILD)/stamp
	@cd $(BUILD) && $(CC) -c $(CFLAGS) -o crt0.o crt0.s
	@cd $(BUILD) && $(CC) -c $(CFLAGS) -o test_min.o test_min.c
	@cd $(BUILD) && $(CC) $(LINKFLAGS) $(LINKLIBS) crt0.o test_min.o -o $(TARGET).elf -lm
	@cd $(BUILD) && $(OBJCOPY) -O srec $(TARGET).elf $(TARGET)_inst.hex -j .text* -j .rodata* -j .eh_frame*
	@cd $(BUILD) && $(OBJCOPY) -O srec $(TARGET).elf $(TARGET)_data.hex -j .data* -j .bss -j .COMMON
	@cd $(BUILD) && $(CONVERT) $(TARGET)_inst.hex inst.pat
	@cd $(BUILD) && $(CONVERT) $(TARGET)_data.hex data.pat
	@cd $(BUILD) && $(OBJDUMP) -S -Mnumeric $(TARGET).elf > $(TARGET).obj
	@touch $@

$(BUILD)/data.pat: $(BUILD)/inst.pat
	@touch $@

clean:
	rm -rf $(BUILD)

.PHONY: all clean
