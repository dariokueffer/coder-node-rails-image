FROM codercom/enterprise-base:ubuntu

USER root
ENV DEBIAN_FRONTEND=noninteractive

# -----------------------------------------------------------------------------
# Base packages
# -----------------------------------------------------------------------------
RUN apt-get update && apt-get install -y \
    software-properties-common \
    curl \
    wget \
    git \
    unzip \
    zip \
    ca-certificates \
    gnupg \
    lsb-release \
    nano \
    vim \
    less \
    jq \
    tree \
    rsync \
    sudo \
    ripgrep \
    fd-find \
    fzf \
    build-essential \
    pkg-config \
    autoconf \
    bison \
    libssl-dev \
    libyaml-dev \
    libreadline-dev \
    zlib1g-dev \
    libffi-dev \
    libgmp-dev \
    libpq-dev \
    libsqlite3-dev \
    libmariadb-dev \
    imagemagick \
    libvips-dev \
 && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# Node.js 22
# -----------------------------------------------------------------------------
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
 && apt-get update \
 && apt-get install -y nodejs \
 && npm install -g \
      npm \
      pnpm \
      yarn \
      typescript \
      eslint \
      prettier \
 && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# Docker CLI + Compose
# -----------------------------------------------------------------------------
RUN install -m 0755 -d /etc/apt/keyrings \
 && curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | gpg --dearmor -o /etc/apt/keyrings/docker.gpg \
 && chmod a+r /etc/apt/keyrings/docker.gpg \
 && echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
    $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
    > /etc/apt/sources.list.d/docker.list \
 && apt-get update \
 && apt-get install -y \
      docker-ce-cli \
      docker-buildx-plugin \
      docker-compose-plugin \
 && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# GitHub CLI
# -----------------------------------------------------------------------------
RUN mkdir -p -m755 /etc/apt/keyrings \
 && wget -qO- https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | tee /etc/apt/keyrings/githubcli-archive-keyring.gpg >/dev/null \
 && chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg \
 && echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    > /etc/apt/sources.list.d/github-cli.list \
 && apt-get update \
 && apt-get install -y gh \
 && rm -rf /var/lib/apt/lists/*

# -----------------------------------------------------------------------------
# Ruby via rbenv
# -----------------------------------------------------------------------------
ENV RBENV_ROOT=/opt/rbenv
ENV PATH="${RBENV_ROOT}/bin:${RBENV_ROOT}/shims:${PATH}"

ARG RUBY_VERSION=3.4.10

RUN git clone --depth 1 https://github.com/rbenv/rbenv.git ${RBENV_ROOT} \
 && git clone --depth 1 https://github.com/rbenv/ruby-build.git \
      ${RBENV_ROOT}/plugins/ruby-build \
 && rbenv install ${RUBY_VERSION} \
 && rbenv global ${RUBY_VERSION} \
 && gem install bundler foreman --no-document \
 && chown -R coder:coder ${RBENV_ROOT}

# -----------------------------------------------------------------------------
# Passwordless sudo
# -----------------------------------------------------------------------------
RUN echo "coder ALL=(ALL) NOPASSWD:ALL" \
    > /etc/sudoers.d/coder \
 && chmod 0440 /etc/sudoers.d/coder

# -----------------------------------------------------------------------------
# Startup script
# -----------------------------------------------------------------------------
COPY start-dev-stack /usr/local/bin/start-dev-stack

RUN chmod +x /usr/local/bin/start-dev-stack

USER coder

WORKDIR /home/coder

CMD ["start-dev-stack"]