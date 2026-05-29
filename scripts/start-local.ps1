# Ragent 本地一键启动（需已安装 Docker、JDK 17+、Maven、Node.js）
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

Write-Host "==> 启动 Docker 依赖..."
Set-Location "$Root\resources\docker\lightweight"
docker compose -f milvus-stack-2.6.6.compose.yaml up -d

Set-Location "$Root\resources\docker"
docker compose -f rocketmq-stack-5.2.0.compose.yaml up -d rmqnamesrv rmqbroker

# PostgreSQL / Redis（Redis 映射 6380，避免与本机 6379 冲突）
if (-not (docker ps -q -f name=ragent-postgres)) {
    docker run -d --name ragent-postgres `
        -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres -e POSTGRES_DB=ragent `
        -p 5432:5432 pgvector/pgvector:pg16
    Start-Sleep -Seconds 8
    Get-Content "$Root\resources\database\schema_pg.sql" -Raw -Encoding UTF8 |
        docker exec -i ragent-postgres psql -U postgres -d ragent
    Get-Content "$Root\resources\database\init_data_pg.sql" -Raw -Encoding UTF8 |
        docker exec -i ragent-postgres psql -U postgres -d ragent
}
if (-not (docker ps -q -f name=ragent-redis)) {
    docker run -d --name ragent-redis -p 6380:6379 `
        swr.cn-north-4.myhuaweicloud.com/ddn-k8s/docker.io/library/redis:7-alpine `
        redis-server --requirepass 123456
}

Write-Host "==> 启动 MCP 服务 (9099)..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$Root\mcp-server'; mvn -q spring-boot:run"

Write-Host "==> 启动后端 (9090, profile=local)..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$Root\bootstrap'; mvn -q spring-boot:run `"-Dspring-boot.run.arguments=--spring.profiles.active=local`""

Write-Host "==> 启动前端 (5173)..."
Start-Process powershell -ArgumentList "-NoExit", "-Command", "cd '$Root\frontend'; npm run dev"

Write-Host ""
Write-Host "访问: http://localhost:5173"
Write-Host "账号: admin / admin"
Write-Host "后端 API: http://localhost:9090/api/ragent"
