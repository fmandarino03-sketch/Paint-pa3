# ---------------------------------------------------------------------------
#  PS3 Paint - Makefile para PSL1GHT (compilacion cruzada con ps3toolchain)
#  Requiere:  export PS3DEV=/usr/local/ps3dev
#             export PSL1GHT=$(PS3DEV)
#  Uso:  make          -> genera build/PS3Paint.elf y PS3Paint.pkg
#        make self     -> genera PS3Paint.self (para probar con ps3load / ejecutar desde USB)
#        make clean
#  Si tu instalacion pone las herramientas en otra ruta, edita BIN y PPUBIN.
# ---------------------------------------------------------------------------
ifeq ($(strip $(PS3DEV)),)
$(error Define PS3DEV, p.ej.: export PS3DEV=/usr/local/ps3dev)
endif
ifeq ($(strip $(PSL1GHT)),)
$(error Define PSL1GHT, p.ej.: export PSL1GHT=$(PS3DEV))
endif

TARGET    := PS3Paint
APPID     := PS3PAINT0
TITLE     := PS3 Paint
CONTENTID := UP0001-$(APPID)_00-0000000000000000

BIN    := $(PS3DEV)/bin
PPUBIN := $(PS3DEV)/ppu/bin
CC     := $(PPUBIN)/powerpc64-ps3-elf-gcc
STRIP  := $(PPUBIN)/powerpc64-ps3-elf-strip
SPRXLINKER := $(BIN)/sprxlinker
MAKE_SELF  := $(BIN)/make_self
MAKE_SELF_NPDRM := $(BIN)/make_self_npdrm
SFO    := $(BIN)/sfo.py
PKG    := $(BIN)/pkg.py

MACHDEP  := -mcpu=cell -mhard-float -fmodulo-sched -ffunction-sections -fdata-sections
CFLAGS   := -O3 -Wall -std=gnu99 $(MACHDEP) -Iinclude -I$(PSL1GHT)/ppu/include -I$(PS3DEV)/portlibs/ppu/include
LDFLAGS  := $(MACHDEP) -Wl,--gc-sections -L$(PSL1GHT)/ppu/lib -L$(PS3DEV)/portlibs/ppu/lib
LIBS     := -lrsx -lgcm_sys -lio -lsysutil -lrt -llv2 -lm

SRC := $(wildcard source/*.c)
OBJ := $(patsubst source/%.c,build/%.o,$(SRC))

.PHONY: all pkg self clean
all: pkg

build:
	mkdir -p build

build/%.o: source/%.c $(wildcard include/*.h) | build
	$(CC) $(CFLAGS) -c $< -o $@

build/$(TARGET).elf: $(OBJ)
	$(CC) $(OBJ) $(LDFLAGS) $(LIBS) -o $@

build/$(TARGET).stripped.elf: build/$(TARGET).elf
	$(STRIP) $< -o $@
	$(SPRXLINKER) $@

# .self "normal" (homebrew sin NPDRM): para ps3load o lanzar desde multiMAN/USB
self: build/$(TARGET).stripped.elf
	$(MAKE_SELF) $< $(TARGET).self
	echo "==> $(TARGET).self"

# .pkg instalable (EBOOT NPDRM + PARAM.SFO + iconos)
pkg: build/$(TARGET).stripped.elf
	rm -rf build/pkg && mkdir -p build/pkg/USRDIR
	$(MAKE_SELF_NPDRM) $< build/pkg/USRDIR/EBOOT.BIN $(CONTENTID)
	cp ICON0.PNG PIC1.PNG build/pkg/
	$(SFO) --title "$(TITLE)" --appid "$(APPID)" -f sfo.xml build/pkg/PARAM.SFO
	$(PKG) --contentid $(CONTENTID) build/pkg/ $(TARGET).pkg
	echo "==> $(TARGET).pkg"

clean:
	rm -rf build $(TARGET).pkg $(TARGET).self
