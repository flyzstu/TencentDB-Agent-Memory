# Kubernetes 前后端分离部署指南 (私有镜像仓库: pkgs.fly97.fun:8443)

本文档提供将 **Team Memory Control (MemoryPanel)** 拆分为前端（React + Nginx）与后端（Node.js / Hono API）独立构建并推送到私有仓库 `pkgs.fly97.fun:8443/xxxxxxxxx`，再部署到 Kubernetes 集群的完整方案。

---

## 1. 架构说明

前后端分离架构下，前端静态资源与后端 API 独立容器化、独立扩缩容：

```
                           ┌───────────────────────────────┐
                           │      Ingress / 负载均衡       │
                           └──────────────┬────────────────┘
                                          │
                   ┌──────────────────────┴──────────────────────┐
                   │ / (页面路由与静态资源)                        │ /api/v1 (业务接口)
                   ▼                                             ▼
        ┌─────────────────────┐                       ┌─────────────────────┐
        │   Frontend Service  │                       │   Backend Service   │
        │   (Port: 80)        │                       │   (Port: 8123)      │
        └──────────┬──────────┘                       └──────────┬──────────┘
                   │                                             │
      ┌────────────┴────────────┐                   ┌────────────┴────────────┐
      ▼                         ▼                   ▼                         ▼
┌───────────┐             ┌───────────┐       ┌───────────┐             ┌───────────┐
│ Nginx Pod │             │ Nginx Pod │       │ Node.js   │             │ Node.js   │
│ (Replicas)│             │ (Replicas)│       │ (Replicas)│             │ (Replicas)│
└───────────┘             └───────────┘       └─────┬─────┘             └─────┬─────┘
                                                    │                         │
                                                    └────────────┬────────────┘
                                                                 │
                                                                 ▼
                                                  ┌───────────────────────────────┐
                                                  │ tdai-memory-core (:8420)      │
                                                  │ tdai-knowledge (:8424)        │
                                                  │ tdai-proxy (:8096)            │
                                                  └───────────────────────────────┘
```

- **前端 (`memory-panel-frontend`)**：
  - 基于 `nginx:alpine` 镜像托管 React SPA 编译产物；
  - Nginx 配置了 SPA 路由兜底（`try_files $uri $uri/ /index.html;`）；
  - 同时配置了反向代理，将 `/api/v1/` 与 `/health` 透明转发至 `memory-panel-backend:8123`。
- **后端 (`memory-panel-backend`)**：
  - 纯轻量 Node.js API 容器（基于 `MemoryPanel/docker/backend/Dockerfile`），不再打包前端静态资源；
  - 监听 `8123` 端口，提供 `/api/v1/*` 实例与租户管理路由；
  - 通过 ConfigMap 挂载 `metadata-instances.json`，通过 Secret 注入服务间通讯 Token。

---

## 2. 镜像构建与推送

镜像统一推送至私有镜像仓库：`pkgs.fly97.fun:8443/xxxxxxxxx`。

### 2.1 一键自动化构建与推送

项目提供了自动化构建与推送脚本：

```bash
# 默认推送到 pkgs.fly97.fun:8443/xxxxxxxxx:latest
./deploy/k8s/build-and-push.sh

# 自定义目标仓库前缀或版本标签：
# 格式: ./deploy/k8s/build-and-push.sh <REGISTRY_PREFIX> <TAG>
./deploy/k8s/build-and-push.sh pkgs.fly97.fun:8443/xxxxxxxxx v1.0.0
```

### 2.2 手动构建与推送步骤

```bash
# 1. 登录私有仓库（若未登录）
docker login pkgs.fly97.fun:8443

# 2. 构建并推送前端镜像
cd MemoryPanel/web
docker build -t pkgs.fly97.fun:8443/xxxxxxxxx/memory-panel-frontend:latest -f Dockerfile .
docker push pkgs.fly97.fun:8443/xxxxxxxxx/memory-panel-frontend:latest

# 3. 构建并推送后端镜像
cd ../MemoryPanel
docker build -t pkgs.fly97.fun:8443/xxxxxxxxx/memory-panel-backend:latest -f docker/backend/Dockerfile .
docker push pkgs.fly97.fun:8443/xxxxxxxxx/memory-panel-backend:latest
```

---

## 3. Kubernetes 部署

部署清单位于 `deploy/k8s/` 目录：

| 文件 | 说明 |
|---|---|
| `deployment.yaml` | **前后端合一完整清单**（包含 Namespace, 前端/后端 Deployment, Service, ConfigMap, Secret, Ingress，已配置 imagePullSecrets） |
| `frontend-deployment.yaml` | 前端独立清单（Deployment + Service + Nginx ConfigMap） |
| `backend-deployment.yaml` | 后端独立清单（Deployment + Service + 实例配置 ConfigMap + Secret） |
| `ingress.yaml` | 统一 Ingress 入口规则 |
| `build-and-push.sh` | 自动化镜像构建与推送脚本 |

### 3.1 配置镜像拉取密钥 (imagePullSecrets)

若 K8s 集群未预先配置私有仓库访问凭证，可通过以下命令创建 `regcred`：

```bash
kubectl create namespace tencentdb-agent-memory

kubectl create secret docker-registry regcred \
  --docker-server=pkgs.fly97.fun:8443 \
  --docker-username=admin \
  --docker-password=adminadmin \
  -n tencentdb-agent-memory
```

*（注：`deployment.yaml` 中也已内嵌了包含相应授权凭证的 Secret 模板，执行 `kubectl apply -f deployment.yaml` 时会自动创建）*

### 3.2 一键部署全部

```bash
# 应用完整前后端部署清单
kubectl apply -f deploy/k8s/deployment.yaml
```

### 3.3 分模块独立部署

```bash
# 1. 部署后端
kubectl apply -f deploy/k8s/backend-deployment.yaml

# 2. 部署前端
kubectl apply -f deploy/k8s/frontend-deployment.yaml

# 3. 部署 Ingress（域名接入）
kubectl apply -f deploy/k8s/ingress.yaml
```

---

## 4. 滚动更新与验证

### 4.1 触发滚动更新

更新镜像后如使用 `latest` 标签，可通过 rollout restart 立即更新：

```bash
kubectl rollout restart deployment/memory-panel-frontend -n tencentdb-agent-memory
kubectl rollout restart deployment/memory-panel-backend -n tencentdb-agent-memory
```

### 4.2 访问验证

```bash
# 查看 Pod 状态
kubectl get pods -n tencentdb-agent-memory

# 本地端口转发测试前端
kubectl port-forward svc/memory-panel-frontend 8080:80 -n tencentdb-agent-memory
# 浏览器打开 http://localhost:8080

# 本地端口转发测试后端 API
kubectl port-forward svc/memory-panel-backend 8123:8123 -n tencentdb-agent-memory
curl http://localhost:8123/health
```
