# logops 日志分析服务
课程实验项目：基于 Shell + Docker 的 Web 访问日志分析与可视化报告服务。

## 一、实验目的
1. 掌握 Linux Shell 脚本编写，实现日志采集、统计、报告生成、服务巡检。
2. 理解 Docker 容器与容器编排，实现服务一键构建、部署与启停。
3. 验证脚本幂等性、定时任务、异常告警、数据持久化等特性。
4. 在阿里云 Workbench 远程环境完成复现，验证项目可移植性。

## 二、运行环境
- **操作系统**：Ubuntu 20.04 / 22.04（阿里云 ECS）
- **依赖软件**：Git、Docker、Docker Compose
- **操作终端**：阿里云 Workbench、本地 Terminal
- **服务端口**：8080

## 三、项目目录结构
```text
logops/
├── conf/            # 配置文件（定时任务、参数配置）
├── data/
│   └── logs/        # 存放原始访问日志
├── out/             # 输出目录：分析报告、汇总表、告警日志
├── init.sh          # 环境初始化脚本（幂等）
├── gen_logs.sh      # 生成模拟访问日志
├── analyze.sh       # 日志分析脚本，输出 Markdown 报告
├── deploy.sh        # 一键构建、启动容器服务
├── check.sh         # 服务健康巡检脚本，异常输出告警
├── Dockerfile
├── compose.yml
└── README.md

## 四、功能清单

表格

| 脚本 / 文件 | 功能 |
| --- | --- |
| init.sh | 初始化目录与环境变量，支持幂等执行 |
| gen_logs.sh | 生成模拟访问日志 |
| analyze.sh | 统计请求量、独立 IP、状态码、热门页面，输出报告 |
| deploy.sh | 容器一键构建部署 |
| check.sh | 健康检查与异常告警 |
| crontab | 配置定时巡检 |

## 五、快速部署流程

### 1. 克隆代码
git clone https://github.com/yangxinyi1205/logops.git
cd logops
chmod +x *.sh

### 2. 初始化环境
./init.sh

### 3. 生成测试日志
./gen_logs.sh 2000

生成指定行数的模拟 Nginx 访问日志，用于测试分析流程。

### 4. 执行日志分析
./analyze.sh

执行完成后，在 `out/` 目录生成报告 `report.md` 和统计汇总文件。

### 5. 一键部署 Web 服务
./deploy.sh

自动构建镜像、启动容器，部署 Nginx 服务并提供报告访问。
部署成功后，可通过以下地址查看分析报告：
http://服务器IP:8080/report/report.md

### 6. 服务巡检
./check.sh

正常状态返回 0；服务异常时写入告警日志 `out/alert.log`，并返回非 0 退出码。

### 7. 配置定时巡检
crontab conf/logops.cron
crontab -l

加载定时任务，周期性自动巡检服务状态。

## 六、验证与测试要点
1. 初始化脚本连续执行两次，验证幂等性。
2. 日志生成后，使用 `wc`、`awk` 手工统计，并与脚本输出指标比对。
3. 使用 `docker compose ps` 查看容器健康状态。
4. 使用 curl、浏览器访问报告页面，验证 Web 服务。
5. 停止 web 容器，测试巡检脚本的告警功能。
6. 重启容器，验证报告文件持久化及服务恢复情况。

## 七、常用命令
查看容器状态：
docker compose ps

访问报告：
curl http://127.0.0.1:8080/report/report.md

手工统计日志行数：
wc -l < data/logs/access.log

重启容器：
docker compose restart

停止服务：
docker compose down

## 八、人员工作分配
