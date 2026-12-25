# 阶段 1：构建前端静态产物
FROM node:22-alpine AS builder

WORKDIR /app

# 配置国内 npm 加速源
RUN npm config set registry https://registry.npmmirror.com

# 先拷贝 package.json 与 lock 文件以利用缓存
COPY package*.json ./

RUN npm install --no-audit --no-fund

# 拷贝前端全部源码并执行构建
COPY . ./
RUN npm run build

# 阶段 2：轻量 Nginx 运行时镜像
FROM nginx:1.27-alpine AS runtime

LABEL maintainer="TencentDB Agent Memory Team"

# 拷贝自定义 Nginx 配置文件
COPY nginx.conf /etc/nginx/conf.d/default.conf

# 拷贝静态资源产物
COPY --from=builder /app/dist /usr/share/nginx/html

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
