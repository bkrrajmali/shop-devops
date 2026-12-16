FROM alpine:3.24
# Installed from Alpine, so every build picks up the newest security fixes.
RUN apk add --no-cache nginx
COPY main.conf /etc/nginx/nginx.conf
COPY nginx.conf /etc/nginx/http.d/default.conf
COPY site /usr/share/nginx/html
USER 101
EXPOSE 8080
STOPSIGNAL SIGQUIT
CMD ["nginx", "-e", "stderr", "-g", "daemon off;"]
