#!/usr/bin/env bash
# ==============================================================================
# 镜像构建与推送脚本 (前端 + 后端)
# 默认推送目标: pkgs.fly97.fun:8443/xxxxxxxxx
# ==============================================================================

set -euo pipefail

# 默认配置
DEFAULT_REGISTRY="pkgs.fly97.fun:8443/xxxxxxxxx"
REGISTRY="${1:-${REGISTRY_PREFIX:-$DEFAULT_REGISTRY}}"
TAG="${2:-${TAG:-latest}}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

FRONTEND_DIR="${REPO_ROOT}/MemoryPanel/web"
BACKEND_DIR="${REPO_ROOT}/MemoryPanel"

FRONTEND_IMAGE="${REGISTRY}/memory-panel-frontend:${TAG}"
BACKEND_IMAGE="${REGISTRY}/memory-panel-backend:${TAG}"

echo "=========================================================="
echo " 镜像构建与推送配置"
echo "=========================================================="
echo "仓库地址 (REGISTRY) : ${REGISTRY}"
echo "镜像标签 (TAG)      : ${TAG}"
echo "前端镜像目标        : ${FRONTEND_IMAGE}"
echo "后端镜像目标        : ${BACKEND_IMAGE}"
echo "=========================================================="

# 检查 Docker 是否运行
if ! docker info >/dev/null 2>&1; then
  echo "错误: Docker 未运行，请先启动 Docker 服务！" >&2
  exit 1
fi

# 1. 构建并推送前端镜像
echo ""
echo "[1/4] 构建前端镜像: ${FRONTEND_IMAGE} ..."
docker build -t "${FRONTEND_IMAGE}" -f "${FRONTEND_DIR}/Dockerfile" "${FRONTEND_DIR}"

echo "[2/4] 推送前端镜像: ${FRONTEND_IMAGE} ..."
docker push "${FRONTEND_IMAGE}"

# 2. 构建并推送后端镜像
echo ""
echo "[3/4] 构建后端镜像: ${BACKEND_IMAGE} ..."
docker build -t "${BACKEND_IMAGE}" -f "${BACKEND_DIR}/docker/backend/Dockerfile" "${BACKEND_DIR}"

echo "[4/4] 推送后端镜像: ${BACKEND_IMAGE} ..."
docker push "${BACKEND_IMAGE}"

echo ""
echo "=========================================================="
echo " 构建与推送全部完成！"
echo "=========================================================="
echo "若需部署到 K8s 集群，请执行以下命令："
echo ""
echo "1. 创建/更新拉取私有仓库密钥（如集群未配置）："
echo "   kubectl create secret docker-registry regcred \\"
echo "     --docker-server=pkgs.fly97.fun:8443 \\"
echo "     --docker-username=<username> \\"
echo "     --docker-password=<password> \\"
echo "     -n tencentdb-agent-memory"
echo ""
echo "2. 一键应用部署清单："
echo "   kubectl apply -f ${SCRIPT_DIR}/deployment.yaml"
echo ""
echo "3. 触发 Pod 滚动刷新（如 tag 为 latest）："
echo "   kubectl rollout restart deployment/memory-panel-frontend -n tencentdb-agent-memory"
echo "   kubectl rollout restart deployment/memory-panel-backend -n tencentdb-agent-memory"
echo "=========================================================="
