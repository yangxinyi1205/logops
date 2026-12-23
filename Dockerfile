# Dockerfile —— web 服务镜像（M3）：非 root 运行、监听 8080、内置健康检查
FROM nginx:alpine

# 创建非 root 用户，并准备站点、缓存与临时目录
RUN adduser -D -u 1001 app \
    && mkdir -p /usr/share/nginx/html/report \
                /var/cache/nginx \
                /var/log/nginx \
                /tmp/nginx/client_body /tmp/nginx/proxy \
                /tmp/nginx/fastcgi /tmp/nginx/uwsgi /tmp/nginx/scgi \
    && chown -R app:app /usr/share/nginx/html /var/cache/nginx /var/log/nginx /tmp/nginx

# 自定义站点配置（监听非特权端口 8080）
COPY conf/nginx.conf /etc/nginx/nginx.conf

# 占位首页：自动跳转到报告目录；正式报告由 compose 卷挂载 out 目录覆盖
RUN echo '<h1>logops web</h1><meta http-equiv="refresh" content="0;url=/report/report.md">' \
    > /usr/share/nginx/html/index.html

# 以非 root 身份运行
USER app
EXPOSE 8080

# -e 指定早期错误日志到 app 可写目录，避免写默认 /var/log/nginx 被拒
CMD ["nginx", "-e", "/tmp/nginx/error.log", "-g", "daemon off;"]

HEALTHCHECK --interval=10s --timeout=3s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/ >/dev/null 2>&1 || exit 1
