# Screenlocker-UWP 仓库协作说明

## 范围与约束

- 本仓库是 UWP 客户端。治理改动应限于 CI、文档、模板和开发配置；不要顺手修改业务代码、包身份、Publisher、PhoneProductId、最低系统版本或 LICENSE。
- 不要提交密码、令牌、Cookie、PFX/P12/PVK 私钥、真实用户数据或设备诊断中的敏感信息。
- 共享 CI 固定到组织 `.github` 仓库的已审核提交，不使用浮动分支作为可调用工作流。

## 构建与验证

- 默认分支：`main`。
- UWP 工程：`Screenlocker/Screenlocker.csproj`。
- 纳入 CI 的架构：ARM、x86。
- 清单最低系统版本：`10.0.10586.0`。
- 本地测试或编译检查：`MSBuild Debug/x86 编译检查`。
- CI 先执行 Debug/x86 编译检查，再构建 ARM 与 x86 Release 未签名包并校验架构和最低系统版本。
- Hosted runner 缺少历史 Windows Mobile 扩展 SDK 时，`scripts/Build-CI.ps1` 会生成临时工程覆盖层，选择不高于目标 UAP SDK 的已安装扩展 SDK；不要提交临时工程，也不要修改源码清单的最低系统版本。

Windows 构建需要带 UWP 工作负载的 MSBuild、对应 Windows SDK 和 PowerShell。不要在没有真机证据时把桌面调试结果写成手机验收结论。

## 提交与 PR

- 从默认分支创建独立分支，一个 PR 只处理一个可审查目标。
- 提交说明使用 `docs:`、`ci:`、`chore:` 等前缀；涉及用户可见变化时同步更新 CHANGELOG 的 Unreleased。
- PR 中列出实际运行的命令、架构、结果和未验证环境；基础设施错误与业务缺陷分开记录。
- 更改 Package Identity、Publisher、回调协议、证书或数据路径时，必须在 PR 中明确说明兼容性和升级影响。
