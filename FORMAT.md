# CardShare 跨端格式

## 分享传输

服务地址是 HTTPS 站点的 /cardshare 子路径。本地联调可用 127.0.0.1 的 HTTP 端口。禁止用户信息、查询串或任意重定向。两款应用采用同一套上传、下载与撤销接口。

|方法|相对路径|内容|
|---|---|---|
|POST|/api/packs|application/octet-stream，必须提供 Content-Length。成功返回 201，字段为 id、deleteToken、expiresAt（毫秒）。|
|GET|/s/{id}|浏览器查看页面。完整链接形式为 `/cardshare/s/{id}#{key}`。|
|GET 或 HEAD|/api/packs/{id}|原始 WDP1 密文。X-Fog-Expires 表示到期时间。|
|DELETE|/api/packs/{id}|Authorization 请求头使用 Bearer 和签发的删除口令。口令仅存创建者设备。|
|GET|/health|当前服务版本、路径和格式。|

id、deleteToken 各为 18 个随机字节，链接 key 为 32 个随机字节，均为无填充 Base64URL。WDP1 内容依次为 ASCII 标识 WDP1、12 字节随机 nonce、AES-GCM 密文与 16 字节标签。完整 URL 片段只在客户端使用。密钥、条目密码和删除凭据不得写入日志。

## 角色

单卡 JSON 为 `{"format":"coc7-card","version":1,"data":{...}}`。两种规则沿用同一容器。以 data.ruleSystemId 区分 coc7 与 dnd5e，禁止仅凭容器名判断。角色链接的密文解开后与单卡 JSON 同构。角色名、属性、状态、物品、技能、dnd5e 和 fogLamp 等可扩展字段随卡传递。导入创建独立副本。批量本地角色使用 coc7-bundle，与备团包无关。

## 统一备团包

外层 JSON 使用 format=wudeng.prep、version=2、system=coc7 或 dnd5e、id（22 字符的版次 ID）、title、entries、keeper。每个 entries 元素有字符串 n（3 至 6 位数字，保留前导零）和 data（WDP1 的 Base64URL 编码）。可公开条目包括 scene、clue、item、quest。每条使用独立的 16 字节随机密码。解密后同时校验版次 ID、编号与类型。玩家收到的是 `编号#密码`，仅能解开匹配的一条。

- JSON 的 keeper 是加密底稿的 Base64URL 字符串。ZIP 的首个文件为 prep.json，其中 keeper 固定为 keeper.wd。第二个文件 keeper.wd 是加密底稿的二进制文件。
- 底稿用独立的 32 字节随机恢复码加密。恢复码由原主持设备保存，既不是分享地址的片段，也不是条目口令。底稿内部保留 wudeng.prep v1 的模组字段、edition、条目的 ticket 和 pin；带媒体时内层为 prep.json 和 media/ 组成的 ZIP。该内部结构只在验证主持人密钥后读取，不接受外部 v1 文件。
- 导入按身份处理。玩家模式只解锁公开条目。主持人凭恢复码导入时校验版次、规则和编号。原始 PDF 或 Word、AI 设置、本机分享管理凭据与恢复码不在备团包内。
