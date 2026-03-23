BINARY_NAME=eva
MAIN_PACKAGE=main.go
GO_INSTALL_PATH=github.com/lucmahoux/EVA

ifneq (,$(wildcard .env))
	include .env
	export
endif

.PHONY: all build run install clean

## Compile the binary
build:
	go build -o $(BINARY_NAME) $(MAIN_PACKAGE)

## Run with arguments (ex: make run CMD="branch TASK-123")
run:
	go run $(MAIN_PACKAGE) $(CMD)

## Install to $GOPATH/bin
install:
	go install $(GO_INSTALL_PATH)@latest

## Clean build artifacts
clean:
	rm -f $(BINARY_NAME)
	rm -rf dist/
