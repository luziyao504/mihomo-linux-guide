SHELL := /usr/bin/env bash
CONFIG_DIR ?= $(HOME)/.config/mihomo

.PHONY: help install install-service verify update lint uninstall uninstall-purge

help:
	@echo "make install           安装 mihomo 内核并放入示例配置（不自启）"
	@echo "make install-service   安装并启用 systemd 自启"
	@echo "make verify            运行部署自检"
	@echo "make update            离线模式刷新订阅文件"
	@echo "make lint              本地检查 YAML 语法与 shell 脚本语法"
	@echo "make uninstall         卸载内核与服务（保留配置）"
	@echo "make uninstall-purge   卸载并删除配置目录"

install:
	sudo bash scripts/install.sh --config-dir $(CONFIG_DIR)

install-service:
	sudo bash scripts/install.sh --config-dir $(CONFIG_DIR) --enable-service

verify:
	bash scripts/verify.sh --config-dir $(CONFIG_DIR)

update:
	bash scripts/update-subscription.sh --config-dir $(CONFIG_DIR)

lint:
	python3 -c "import sys,yaml,glob; [yaml.safe_load(open(f,encoding='utf-8')) for f in glob.glob('config/*.yaml')]; print('yaml ok')"
	bash -n scripts/*.sh && echo "bash syntax ok"

uninstall:
	sudo bash scripts/uninstall.sh --config-dir $(CONFIG_DIR)

uninstall-purge:
	sudo bash scripts/uninstall.sh --config-dir $(CONFIG_DIR) --purge
