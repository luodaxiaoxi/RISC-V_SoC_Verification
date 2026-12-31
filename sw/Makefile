# Build the minimal SoC firmware (C + crt0) -> ELF / inst.pat / data.pat
# All outputs and firmware_manifest.json are generated and validated as one group.
PROJECT_ROOT ?= $(abspath ..)
TOOL_EXTENSION ?= /home/ICer/c910_toolchain/bin

CC      := $(TOOL_EXTENSION)/riscv64-unknown-elf-gcc
OBJDUMP := $(TOOL_EXTENSION)/riscv64-unknown-elf-objdump
OBJCOPY := $(TOOL_EXTENSION)/riscv64-unknown-elf-objcopy
CONVERT := $(PROJECT_ROOT)/tools/Srec2vmem
FW_MANIFEST_TOOL := $(PROJECT_ROOT)/06_Tools_and_Scripts/python/build_manifest.py

BUILD   := build
TARGET  := test_min

FW_SOURCES := src/crt0.s src/core_init.h src/core_lsu.s src/linker.lcf test_min.c
BUILD_OUTPUTS := $(BUILD)/$(TARGET).elf $(BUILD)/inst.pat $(BUILD)/data.pat \
                 $(BUILD)/firmware_manifest.json

FLAG_MARCH := -march=rv64imafdcxtheadc -mtune=c910 -mabi=lp64d
CFLAGS     := $(FLAG_MARCH) -c -O2 --specs=nano.specs
LINKFLAGS  := -Tlinker.lcf -nostartfiles $(FLAG_MARCH)
LINKLIBS   := -lc -lgcc

MANIFEST_SOURCES := $(addprefix $(PROJECT_ROOT)/sw/,$(FW_SOURCES)) \
                    $(PROJECT_ROOT)/sw/Makefile

all:
	@if python3 $(FW_MANIFEST_TOOL) fw-check \
	      --project-root "$(PROJECT_ROOT)" --build-dir "$(BUILD)" >/dev/null 2>&1; then \
	  :; \
	else \
	  echo "[fw] building firmware..."; \
	  mkdir -p "$(BUILD)"; \
	  rm -f $(BUILD_OUTPUTS); \
	  cp src/crt0.s src/core_init.h src/core_lsu.s src/linker.lcf "$(BUILD)/"; \
	  cp test_min.c "$(BUILD)/"; \
	  ( cd "$(BUILD)" && \
	    $(CC) -c $(CFLAGS) -o crt0.o crt0.s && \
	    $(CC) -c $(CFLAGS) -o test_min.o test_min.c && \
	    $(CC) $(LINKFLAGS) $(LINKLIBS) crt0.o test_min.o -o $(TARGET).elf -lm && \
	    $(OBJCOPY) -O srec $(TARGET).elf $(TARGET)_inst.hex -j .text* -j .rodata* -j .eh_frame* && \
	    $(OBJCOPY) -O srec $(TARGET).elf $(TARGET)_data.hex -j .data* -j .bss -j .COMMON && \
	    $(CONVERT) $(TARGET)_inst.hex inst.pat && \
	    $(CONVERT) $(TARGET)_data.hex data.pat && \
	    $(OBJDUMP) -S -Mnumeric $(TARGET).elf > $(TARGET).obj ) || \
	    { rm -f $(BUILD_OUTPUTS); echo "[fw] compile FAILED" >&2; exit 1; }; \
	  python3 $(FW_MANIFEST_TOOL) fw-write \
	    --project-root "$(PROJECT_ROOT)" --build-dir "$(BUILD)" \
	    --elf $(TARGET).elf --inst inst.pat --data data.pat \
	    --cc "$(CC)" --cflags "$(CFLAGS)" --linkflags "$(LINKFLAGS)" --libs "$(LINKLIBS)" \
	    $(addprefix --source ,$(MANIFEST_SOURCES)) >/dev/null || \
	    { rm -f $(BUILD_OUTPUTS); echo "[fw] manifest/validation FAILED" >&2; exit 1; }; \
	fi

clean:
	rm -rf $(BUILD)

.PHONY: all clean
