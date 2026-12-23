# logops 日志分析服务

课程实验项目：基于 Shell 脚本 + Docker 容器编排的 Web 访问日志分析与报告服务。新人拿到仓库后，执行一条初始化命令和一条部署命令即可把环境、服务与报告全部就绪；分析结果由脚本从原始日志计算，与手工 grep/awk 核对一致。

- 仓库地址：https://github.com/yangxinyi1205/logops
- 运行环境：Ubuntu 22.04 + Docker 24 + Compose v2（阿里云 ECS 可用 Workbench 网页终端复现）

---

## 一、实验目的

1. 掌握 Linux Shell 脚本编写，完成日志统计、报告生成、服务巡检等流程。
2. 理解 Docker 镜像构建与 Compose 编排，实现服务一键构建、部署、启停与健康检查。
3. 验证脚本幂等性、定时任务、异常告警、数据持久化等工程特性。
4. 在干净环境中从 clone 开始复现，验证项目的可移植性与可复现性。

## 二、项目目录结构

```text
logops/
├── init.sh          # M1 环境初始化：查依赖、建目录、生成 .env（幂等）
├── analyze.sh       # M2 日志分析：输出 report.md 与 summary.csv
├── check.sh         # M5 巡检告警：磁盘/内存/容器，异常写 alert.log 并 exit 1
├── deploy.sh        # M5 一键部署：build → up → 等待 healthy → 出报告 → 打印地址
├── gen_logs.sh      # 模拟访问日志生成器（演示/验收用）
├── Dockerfile       # M3 web 服务镜像：非 root 运行、监听 8080、内置健康检查
├── compose.yml      # M4 编排：web + db、卷、网络、healthcheck、日志限制
├── .env.example     # 环境变量模板（密码不入库）
├── .gitignore       # 忽略 .env、产物与样例日志
├── conf/
│   ├── nginx.conf   # 站点监听、日志路径与报告挂载配置
│   └── logops.cron  # crontab 模板（每 10 分钟巡检）
├── data/logs/       # 输入访问日志；nginxlogs/ 为容器日志目录
├── out/             # 报告与告警产物（不入库）
└── README.md        # 部署说明、验收步骤、分工表
```

## 三、快速开始（三条命令）

在项目根目录下依次执行：

```bash
# 1. 初始化环境（连跑两次可验证幂等，第二次提示“已存在，跳过”）
./init.sh

# 2. 生成样例日志并执行分析（验收时可跳过 gen_logs，直接用真实日志）
./gen_logs.sh 2000 && ./analyze.sh

# 3. 一键部署：构建镜像 → 启动容器 → 等待 healthy → 出报告 → 打印地址
./deploy.sh
```

部署成功后，浏览器访问：

```text
http://<服务器公网IP>:8080/report/report.md
```

> 从远端获取代码：`git clone https://github.com/yangxinyi1205/logops.git && cd logops && chmod +x *.sh`

## 四、功能清单

| 脚本 / 文件 | 功能说明 |
| ---- | ---- |
| `init.sh` | 检查 bash/docker/awk 等依赖与 compose 插件；创建 data/logs、out、conf；由 .env.example 生成 .env 并写入随机密码；重复执行不覆盖已有 .env |
| `analyze.sh` | 接收 `--log`、`--top`、`--out` 参数；输出总请求数、独立 IP 数、TOP N 页面、状态码分布、5xx 明细、按小时趋势；生成 report.md 与 summary.csv |
| `check.sh` | 巡检磁盘（阈值 80%）、内存（阈值 90%）与 web 容器状态；异常追加写入 out/alert.log 并以 1 退出，正常退出 0 |
| `deploy.sh` | 串联构建、启动、健康等待、报告生成与地址输出；任一环节失败触发回滚（docker compose down） |
| `gen_logs.sh` | 按指定行数生成 Nginx combined 风格模拟日志，用于演示与手工比对 |
| `compose.yml` | 编排 web 与 db；配置数据卷、自定义网络、健康检查与日志轮转限制；db 不向宿主暴露端口 |
| `conf/logops.cron` | 定时巡检模板，显式声明 PATH，任务写绝对路径，输出重定向到 out/check.cron.log |

## 五、现场验收六步

1. **展示仓库结构**：`git log`、目录树、README 三条命令。
2. **init.sh 幂等**：连跑两次，第二次输出“已存在，跳过”，不改动 .env。
3. **analyze.sh 分析**：现场跑一次，打开 report.md 与 summary.csv，随机抽一个指标与手工命令核对。
4. **deploy.sh 部署**：等待 web 进入 healthy，浏览器打开报告页面，证明服务在运行。
5. **故障告警**：`docker stop web` 后执行 `./check.sh`，看到非 0 退出码与 out/alert.log 记录。
6. **数据持久化**：`docker inspect` 查看 Mounts，确认卷生效；重启后日志与报告仍在。

### 常用核对命令

```bash
# 查看容器状态（web 应为 Up (healthy)）
docker compose ps

# 访问报告
curl http://127.0.0.1:8080/report/report.md

# 手工统计三项指标，与报告比对
wc -l < data/logs/access.log
awk '{print $1}' data/logs/access.log | sort -u | wc -l
awk '$9 ~ /^5/' data/logs/access.log | wc -l

# 重启服务 / 清理容器
docker compose restart
docker compose down
```

### 定时巡检安装

在项目根目录执行（自动写入当前仓库绝对路径，不写死用户目录）：

```bash
( crontab -l 2>/dev/null | grep -v 'check.sh' ; \
  echo "*/10 * * * * $(pwd)/check.sh >> $(pwd)/out/check.cron.log 2>&1" ) | crontab -
crontab -l
```

## 六、人员工作分配

| 姓名 | 学号 | 角色 | 负责模块 |
| ---- | ---- | ---- | ---- |
| 【待填】 | 【待填】 | 组长 / 架构 | 整体拆分、进度把控、评审提交 |
| 【待填】 | 【待填】 | 脚本开发 A | init.sh、deploy.sh 与参数解析、错误处理（M1、M5） |
| 【待填】 | 【待填】 | 脚本开发 B | analyze.sh 指标算法与报表格式（M2） |
| 【待填】 | 【待填】 | 容器与镜像 | Dockerfile、compose.yml、卷与网络、健康检查（M3、M4） |
| 【待填】 | 【待填】 | 数据与巡检 | 日志准备、check.sh、crontab、告警规则（M5） |
| 【待填】 | 【待填】 | 测试与文档 | 验收清单逐项测试、README、报告与演示材料 |
