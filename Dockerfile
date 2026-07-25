FROM codercom/enterprise-base:ubuntu

USER root
ENV DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# Base packages
# ---------------------------------------------------------------------------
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
    less \
    vim \
    jq \
    rsync \
    sudo \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# PHP 8.3 (Ondřej Surý PPA)
# ---------------------------------------------------------------------------
RUN add-apt-repository -y ppa:ondrej/php \
 && apt-get update \
 && apt-get install -y \
    php8.3 \
    php8.3-cli \
    php8.3-fpm \
    php8.3-common \
    php8.3-mysql \
    php8.3-curl \
    php8.3-gd \
    php8.3-mbstring \
    php8.3-xml \
    php8.3-zip \
    php8.3-intl \
    php8.3-bcmath \
    php8.3-imagick \
    php8.3-soap \
    php8.3-opcache \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# nginx
# ---------------------------------------------------------------------------
RUN apt-get update \
 && apt-get install -y nginx \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# MariaDB
# ---------------------------------------------------------------------------
RUN apt-get update \
 && apt-get install -y \
    mariadb-server \
    mariadb-client \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# Composer
# ---------------------------------------------------------------------------
RUN curl -sS https://getcomposer.org/installer \
    | php -- --install-dir=/usr/local/bin --filename=composer

# ---------------------------------------------------------------------------
# WP-CLI
# ---------------------------------------------------------------------------
RUN curl -fsSL \
    https://raw.githubusercontent.com/wp-cli/builds/gh-pages/phar/wp-cli.phar \
    -o /usr/local/bin/wp \
 && chmod +x /usr/local/bin/wp \
 && wp --allow-root --version

# ---------------------------------------------------------------------------
# Node.js LTS (22.x)
# ---------------------------------------------------------------------------
RUN curl -fsSL https://deb.nodesource.com/setup_22.x | bash - \
 && apt-get install -y nodejs \
 && npm install -g npm@latest \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# Ruby via rbenv (compiled from source) + Rails
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y \
    build-essential \
    libssl-dev \
    libreadline-dev \
    zlib1g-dev \
    libyaml-dev \
    libffi-dev \
    libgmp-dev \
    libpq-dev \
    libsqlite3-dev \
    libmariadb-dev \
    autoconf \
    bison \
 && rm -rf /var/lib/apt/lists/*

ENV RBENV_ROOT=/opt/rbenv
ENV PATH="${RBENV_ROOT}/shims:${RBENV_ROOT}/bin:${PATH}"

ARG RUBY_VERSION=3.4.10
RUN git clone --depth 1 https://github.com/rbenv/rbenv.git ${RBENV_ROOT} \
 && git clone --depth 1 https://github.com/rbenv/ruby-build.git ${RBENV_ROOT}/plugins/ruby-build \
 && rbenv install ${RUBY_VERSION} \
 && rbenv global ${RUBY_VERSION} \
 && gem install bundler rails --no-document \
 && chown -R coder:coder ${RBENV_ROOT}

# ---------------------------------------------------------------------------
# PHP-FPM runs as coder
# ---------------------------------------------------------------------------
RUN sed -i 's/^user = www-data/user = coder/' \
        /etc/php/8.3/fpm/pool.d/www.conf \
 && sed -i 's/^group = www-data/group = coder/' \
        /etc/php/8.3/fpm/pool.d/www.conf \
 && sed -i 's/^listen.owner = www-data/listen.owner = coder/' \
        /etc/php/8.3/fpm/pool.d/www.conf \
 && sed -i 's/^listen.group = www-data/listen.group = coder/' \
        /etc/php/8.3/fpm/pool.d/www.conf

# ---------------------------------------------------------------------------
# nginx: workers as coder, port 8080, serve WordPress
# ---------------------------------------------------------------------------
RUN sed -i 's|^user .*|user coder;|' /etc/nginx/nginx.conf \
 && sed -i 's|^pid .*|pid /run/nginx/nginx.pid;|' /etc/nginx/nginx.conf \
 && printf '%s\n' \
    'server {' \
    '    listen 8080 default_server;' \
    '    listen [::]:8080 default_server;' \
    '    root /home/coder/sites/wordpress;' \
    '    index index.php index.html;' \
    '    server_name _;' \
    '    client_max_body_size 128M;' \
    '    location / {' \
    '        try_files $uri $uri/ /index.php?$args;' \
    '    }' \
    '    location ~ \.php$ {' \
    '        include snippets/fastcgi-php.conf;' \
    '        fastcgi_pass unix:/run/php/php8.3-fpm.sock;' \
    '    }' \
    '}' \
    > /etc/nginx/sites-available/default

# ---------------------------------------------------------------------------
# MariaDB: datadir + socket + pid under /home/coder (persisted volume)
# ---------------------------------------------------------------------------
RUN printf '%s\n' \
    '[mysqld]' \
    'datadir = /home/coder/.local/share/mariadb' \
    'socket = /home/coder/.local/run/mysqld.sock' \
    'pid-file = /home/coder/.local/run/mysqld.pid' \
    'user = coder' \
    'bind-address = 127.0.0.1' \
    'skip-log-bin' \
    '' \
    '[client]' \
    'socket = /home/coder/.local/run/mysqld.sock' \
    > /etc/mysql/mariadb.conf.d/99-coder.cnf

# ---------------------------------------------------------------------------
# PHP development settings
# ---------------------------------------------------------------------------
RUN printf '%s\n' \
    'memory_limit = 512M' \
    'upload_max_filesize = 128M' \
    'post_max_size = 128M' \
    'max_execution_time = 300' \
    'display_errors = On' \
    'display_startup_errors = On' \
    'error_reporting = E_ALL' \
    'mysqli.default_socket = /home/coder/.local/run/mysqld.sock' \
    'pdo_mysql.default_socket = /home/coder/.local/run/mysqld.sock' \
    > /etc/php/8.3/fpm/conf.d/99-dev.ini \
 && cp /etc/php/8.3/fpm/conf.d/99-dev.ini \
       /etc/php/8.3/cli/conf.d/99-dev.ini

# ---------------------------------------------------------------------------
# Startup helper
# ---------------------------------------------------------------------------
COPY start-dev-stack /usr/local/bin/start-dev-stack
RUN chmod +x /usr/local/bin/start-dev-stack

# ---------------------------------------------------------------------------
# Passwordless sudo
# ---------------------------------------------------------------------------
RUN echo "coder ALL=(ALL) NOPASSWD:ALL" \
    > /etc/sudoers.d/coder \
 && chmod 0440 /etc/sudoers.d/coder

USER coder

WORKDIR /home/coder