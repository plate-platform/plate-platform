    gzip on;
    gzip_types text/plain text/css application/json application/javascript text/xml application/xml text/javascript;

    # Docker's embedded DNS; variables below keep nginx booting if an API is still starting.
    resolver 127.0.0.11 valid=10s;

    location /health {
        access_log off;
        default_type text/plain;
        return 200 "healthy\n";
    }

    # config.js is rendered at start; never cache it.
    location = /config.js {
        add_header Cache-Control "no-store";
    }
    # Vite rewrites /config.js to /mfe/<name>/config.js in MFEs that ship it as a public asset.
    location ~ ^/mfe/[^/]+/config\.js$ {
        rewrite ^ /config.js last;
    }

    # Every origin proxies the APIs under /_api/<service>/ so iframes on other ports need no CORS.
    location ~ ^/_api/origin/(.*)$ {
        set $up http://origin-api:8081/$1$is_args$args;
        proxy_pass $up;
        include /etc/nginx/conf.d/proxy.inc;
    }
    location ~ ^/_api/workloads/(.*)$ {
        set $up http://workloads-api:8088/$1$is_args$args;
        proxy_pass $up;
        include /etc/nginx/conf.d/proxy.inc;
    }
    location ~ ^/_api/flows/(.*)$ {
        set $up http://flows-api:8086/$1$is_args$args;
        proxy_pass $up;
        include /etc/nginx/conf.d/proxy.inc;
    }
    location ~ ^/_api/assure/(.*)$ {
        set $up http://assure-api:8085/$1$is_args$args;
        proxy_pass $up;
        include /etc/nginx/conf.d/proxy.inc;
    }
    location ~ ^/_api/cost/(.*)$ {
        set $up http://cost-api:8090/$1$is_args$args;
        proxy_pass $up;
        include /etc/nginx/conf.d/proxy.inc;
    }
    # Chat streams tokens, so buffering must be off.
    location ~ ^/_api/chat/(.*)$ {
        set $up http://ai-chat-api:3010/$1$is_args$args;
        proxy_pass $up;
        proxy_buffering off;
        include /etc/nginx/conf.d/proxy.inc;
    }

    location ~* \.(js|css|png|jpg|jpeg|gif|ico|svg|woff|woff2|ttf|eot)$ {
        expires 1y;
        add_header Cache-Control "public, immutable";
    }
