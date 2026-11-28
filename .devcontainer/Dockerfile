FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

ARG CLAUDE_CODE_VERSION=2.1.322
ARG NODE_MAJOR=22

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8 \
    PYTHONIOENCODING=UTF-8 \
    PYTHONUTF8=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1 \
    PATH="/home/vscode/.local/bin:/opt/venv/bin:${PATH}"

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        ccache \
        curl \
        g++ \
        git \
        gnupg \
        iverilog \
        libfl-dev \
        liblz4-dev \
        libxml2-utils \
        make \
        perl \
        python3 \
        python3-dev \
        python3-pip \
        python3-venv \
        tcl \
        verilator \
        yosys \
        z3 \
        zlib1g-dev \
    && install -d -m 0755 /etc/apt/keyrings \
    && curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key | gpg --dearmor -o /etc/apt/keyrings/nodesource.gpg \
    && echo "deb [signed-by=/etc/apt/keyrings/nodesource.gpg] https://deb.nodesource.com/node_${NODE_MAJOR}.x nodistro main" \
         > /etc/apt/sources.list.d/nodesource.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends nodejs \
    && npm install -g "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}" \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

RUN python3 -m venv /opt/venv \
    && /opt/venv/bin/pip install --upgrade pip setuptools wheel \
    && /opt/venv/bin/pip install cocotb==1.9.2 pyuvm==4.0.1 \
    && chown -R vscode:vscode /opt/venv

RUN printf 'export PATH="$HOME/.local/bin:/opt/venv/bin:$PATH"\n' > /etc/profile.d/99-dev-path.sh \
    && printf '\nexport PATH="$HOME/.local/bin:/opt/venv/bin:$PATH"\n' >> /home/vscode/.bashrc

USER vscode
