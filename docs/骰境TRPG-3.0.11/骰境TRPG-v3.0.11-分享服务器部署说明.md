# 骰境 TRPG 3.0.11 分享服务部署说明

本说明交给可从中国境内访问目标服务器的部署人员或 agent。目标为 Ubuntu 主机 203.0.113.10。当前没有进行线上部署。补丁只在本机留存的分享服务代码上验证过，实际路径、端口及运行用户以生产配置为准。

## 变更范围

- CoC 与 D&D 共用原有分享地址 `http://203.0.113.10/coc`。客户端向 `/coc/api/cards` 提交只读快照，浏览器打开 `/coc/s/<id>`。保留读取和删除接口、原有分享 ID、过期策略、数据库和访问限制。
- 仅当分享数据的 `ruleSystemId` 为 `dnd5e` 时，使用新页面。无规则标记和 CoC 卡沿用旧渲染函数。旧的 D&D 链接可能缺少技能和法术字段，安装新 APK 后重新分享即可补全。更新会生成新链接，旧链接需要失效时请先在本机删除旧分享。
- 不改动 `/room`、房间服务、数据库结构、防火墙、Nginx 或地域访问限制。原分享服务仍由 Nginx 移除 `/coc` 前缀后转发。正常情况下无需新增端口。
- 交付包中无私钥、口令、用户角色卡和数据库。仅使用已授权的本机 SSH 凭据登录，勿将密钥上传到服务器、代码仓库或日志。

## 一、核对生产配置

在服务器上使用现有运维账号。检查服务名、Python 入口、端口及子路径。不要输出整份环境变量或服务凭据。

```bash
sudo systemctl is-active coc-share.service
sudo systemctl show coc-share.service -p WorkingDirectory -p User
sudo stat /opt/coc-share/server.py
curl -fsS http://127.0.0.1:12700/health
curl -fsS -H 'Host: 203.0.113.10' http://127.0.0.1/coc/health
```

根据原项目记录，预期服务为 `coc-share.service`，入口为 `/opt/coc-share/server.py`，上游健康检查返回 `service=coc-share` 和 `ok=true`。若端口不同，后续 deploy.py 命令均追加 `--port 实际端口`。若路径、入口、服务名或页面框架不同，先按本文末尾手动合并，切勿覆盖生产文件。部署前按已有备份流程保留服务配置和数据库一致性备份。若使用 SQLite，可对已确认的数据库通过 sqlite3 的 .backup 操作备份，勿重建或清空数据库。

## 二、解包与预检

将附件 ZIP 用现有 SSH 文件传输方式放到服务器的私有工作目录，文件名可改为 share.zip。下列命令在该目录执行。需要 Python 3.9 及以上，仅用标准库。脚本由运维人员核对后在受控目录运行，目录不可由其他用户写入。

```bash
set -eu
umask 077
echo '1e5113e3ea7a3325c6a80d3a72f2338d0f63c43ff3aee194de4cbd7fb796bc0e  share.zip' | sha256sum -c -
mkdir share-311
python3 -m zipfile -e share.zip share-311
cd share-311
python3 -B check_view.py
sudo python3 -B deploy.py --check
```

离线测试会故意模拟一次失败并恢复临时文件，末行应为 `Offline rollback simulation OK`。预检只检查活动服务、健康接口、入口、补丁可编译性和重复执行一致性，打印新旧 SHA-256。建议先生成候选文件检查差异，确认只增加 D&D 渲染函数及原入口的规则分流。

```bash
sudo python3 -B patch.py /opt/coc-share/server.py candidate.py
sudo diff -u /opt/coc-share/server.py candidate.py || test "$?" -eq 1
```

candidate.py 必须为新文件，脚本不会覆盖同名文件。若提示已安装且前后哈希一致，跳到第四节。若预检报错，先排查，禁止跳过检查直接替换代码。

## 三、执行部署

选择低峰期，分享服务有一次短暂重启。将命令输出的 Backup 路径保留在部署记录中。

```bash
sudo python3 -B deploy.py --apply
```

脚本会核对源文件、获取部署锁、在同目录保存带时间戳的 server.py 副本、原子替换入口并仅重启 coc-share.service。重启后检查健康状态，对 D&D 和 CoC 各创建一张合成卡，验证页面、API 和删除后 404。若本机健康检查或联调失败，会尝试恢复原代码并再次重启。若恢复也报错，执行第五节。服务若设置了限流，请避开请求高峰。测试仅删除自身创建的卡。

## 四、从境内验证公开入口

```bash
python3 -B smoke.py http://203.0.113.10/coc
```

建议在能直达公网地址的境内客户端执行。若服务器不支持用自身公网地址回连，勿因此修改防火墙。需要检查原 `COC_SHARE_PUBLIC_BASE` 是否与实际公开入口一致，不能缺少 /coc，不能在末尾再加 /api/cards。若已有可用 HTTPS 域名，优先用该域名的完整 /coc 地址执行测试并在客户端使用同一地址。HTTP 明文会传送角色内容和删除口令。

- 两行输出均应含 `create / render / read / delete / 404 OK`。公网验证单独运行，失败时需人工确认是否执行第五节。
- Android 设置中填分享地址 `203.0.113.10/coc`，跑团地址保留 `203.0.113.10/room`。在 D&D 角色详情或车卡完成页点「创建分享链接」，用浏览器打开。核对角色名、职业等级、六维、熟练、18 项技能、豁免、生命、AC、先攻、装备、法术位和背景。D&D 页面不应出现 SAN、极难成功或神话法术。确认 0 HP 显示为 0。
- 再用一张 CoC 测试卡创建、打开并删除，抽查一条获准使用的旧链接。确认原房间服务仍可连接。记录验证时间、服务状态与测试结果，不提交真实角色内容、管理口令、数据库或私钥。

## 五、手动恢复

只恢复本次替换的 Python 文件。将 BACKUP 改成第三节输出的准确路径。不要覆盖数据库、Nginx 或房间服务。

```bash
set -eu
BACKUP='/opt/coc-share/server.py.pre-dnd-替换为实际值'
sudo test -f "$BACKUP"
sudo cp -p -- "$BACKUP" /opt/coc-share/.restore-311.py
sudo mv -f -- /opt/coc-share/.restore-311.py /opt/coc-share/server.py
sudo systemctl restart coc-share.service
sudo systemctl is-active coc-share.service
curl -fsS http://127.0.0.1:12700/health
```

## 入口不一致时的手动合并

若现网已重构，参考 dnd_view.py 的纯渲染函数。保留原服务查库、过期检查、私密限制及响应头。仅在原有读卡授权成功后，按数据里的规则标记选择页面。原有非 D&D 分支原样保留。下例中 data 是解压后的 data 对象，cid 是已有分享编号。

```python
if isinstance(data, dict) and data.get("ruleSystemId") == "dnd5e":
    return self._send(200, render_dnd5e_card(cid, data), "text/html; charset=utf-8")
```

别把整个原始角色 JSON 拼进 HTML。新函数按字段转义，页面不依赖外部脚本、字体或图片。若本机缺少当前服务器源码，绝不能用历史版本 server.py 覆盖现网。
