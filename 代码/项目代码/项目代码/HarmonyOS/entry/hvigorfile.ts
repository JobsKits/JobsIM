import { createHash } from 'node:crypto';
import { existsSync, lstatSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { hvigor, type HvigorPlugin } from '@ohos/hvigor';
import { hapTasks, OhosPluginId, type OhosHapContext } from '@ohos/hvigor-ohos-plugin';
const deploymentReceipt = require('./Deployment.cjs');

const deploymentResources: HvigorPlugin = {
  pluginId: 'jobsim-deployment-receipt',
  apply(node) {
    const tasks = hvigor.getCommandEntryTask() ?? [];
    if (!tasks.some((task) => /assemble|build|compile|package|preview/i.test(task))) return;
    const entry = node.getNodePath();
    const resource = 'rawfile/jobsim-frontend-build.json';
    if (existsSync(join(entry, 'src/main/resources', resource))) {
      throw new Error('请移除源码资源中的旧部署收据，再重新构建 JobsIM。');
    }
    const context: OhosHapContext = node.getContext(OhosPluginId.OHOS_HAP_PLUGIN);
    const receipt = deploymentReceipt(entry, context.getBuildMode());
    if (!receipt) return;

    // 按收据隔离增量构建和不同模式，不向源码资源目录写入本地地址。
    const content = JSON.stringify(receipt) + '\n';
    const key = createHash('sha256').update(content).digest('hex');
    const dir = `./.hvigor/jobsim/${key}/resources`;
    mkdirSync(join(entry, dir, 'rawfile'), { recursive: true });
    const output = join(entry, dir, resource);
    if (!existsSync(output)) {
      writeFileSync(output, content, { flag: 'wx', mode: 0o600 });
    } else if (!lstatSync(output).isFile() || readFileSync(output, 'utf8') !== content) {
      throw new Error('JobsIM 构建缓存与本轮部署资料不一致。' + output);
    }
    const profile = context.getBuildProfileOpt();
    const target = profile.targets?.find((target) => target.name === 'default');
    if (!target) throw new Error('JobsIM 缺少 default 构建目标。');
    target.resource = { directories: [...(target.resource?.directories ?? ['./src/main/resources']), dir] };
    context.setBuildProfileOpt(profile);
  },
};

export default { system: hapTasks, plugins: [deploymentResources] };
