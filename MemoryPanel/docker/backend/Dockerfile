FROM node:22-alpine AS runtime

LABEL maintainer="TencentDB Agent Memory Team"

WORKDIR /app

# 安装 curl 用于健康探测（alpine 自带包管理，极快）
RUN sed -i 's/dl-cdn.alpinelinux.org/mirrors.tencent.com/g' /etc/apk/repositories \
    && apk add --no-cache curl

# 配置国内 npm 加速源
RUN npm config set registry https://registry.npmmirror.com

# 拷贝依赖配置并安装
COPY package*.json ./
RUN npm install --no-audit --no-fund

# 拷贝后端源码与 TypeScript 配置
COPY tsconfig.json ./
COPY src/ ./src/

# 创建配置与日志目录
RUN mkdir -p /app/config /data/panel /app/logs

ENV NODE_ENV=production \
    PANEL_PORT=8123 \
    METADATA_INSTANCES_CONFIG=/app/config/metadata-instances.json \
    LOG_LEVEL=info \
    LOG_FORMAT=json

EXPOSE 8123

HEALTHCHECK --interval=15s --timeout=5s --retries=3 --start-period=15s \
  CMD curl -fsS http://127.0.0.1:${PANEL_PORT}/health >/dev/null || exit 1

CMD ["node", "--import", "tsx/esm", "src/index.ts"]
