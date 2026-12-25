MOIL ?= moil
PREFIX ?= $(HOME)/.local
SOURCES := $(wildcard *.moi)
.PHONY: all test test-native install

all: mpkg.mlbc

mpkg.mlbc: $(SOURCES) moislang.properties
	"$(MOIL)" build Main.moi -o "$@"

build/mpkg: $(SOURCES) moislang.properties
	mkdir -p build
	"$(MOIL)" build Main.moi --native -o "$@"

test: mpkg.mlbc
	"$(MOIL)" run Contracts.moi
	"$(MOIL)" run LockContracts.moi
	MOIL_REGISTRY=https://invalid.example MOIL_REGISTRY_TOKEN=fixture MOIL_BKTREGISTRY_ENDPOINT= "$(MOIL)" run TransportContracts.moi
	"$(MOIL)" build ClientContracts.moi -o client-test.mlbc
	"$(MOIL)" build ProjectContracts.moi -o project-test.mlbc
	sh test.sh "$(MOIL)" "$(CURDIR)/mpkg.mlbc"

test-native: build/mpkg
	"$(MOIL)" build LockContracts.moi --native -o build/locks
	./build/locks
	"$(MOIL)" build TransportContracts.moi --native -o build/transport
	MOIL_REGISTRY=https://invalid.example MOIL_REGISTRY_TOKEN=fixture MOIL_BKTREGISTRY_ENDPOINT= ./build/transport
	"$(MOIL)" build ClientContracts.moi --native -o build/client
	"$(MOIL)" build ProjectContracts.moi --native -o build/project
	sh test.sh "$(MOIL)" "$(CURDIR)/build/mpkg" native

install: build/mpkg
	install -d "$(DESTDIR)$(PREFIX)/bin" "$(DESTDIR)$(PREFIX)/libexec/mpkg"
	install -m 755 build/mpkg "$(DESTDIR)$(PREFIX)/libexec/mpkg/client"
	install -m 755 mpkg.sh "$(DESTDIR)$(PREFIX)/bin/mpkg"
