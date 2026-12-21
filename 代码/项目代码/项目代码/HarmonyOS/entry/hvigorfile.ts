import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { hvigor, type HvigorPlugin } from '@ohos/hvigor';
import { hapTasks } from '@ohos/hvigor-ohos-plugin';

const deploymentReceipt: HvigorPlugin = {
  pluginId: 'jobsim-deployment-receipt',
  apply(node) {
    hvigor.taskGraphResolved(() => {
      const targets = hvigor.getCommandEntryTask() ?? [];
      if (!targets.some((target) => /assemble|build|compile|package|preview/i.test(target))) return;
      const source = process.env.JOBS_IM_FRONTEND_BUILD_RECEIPT;
      if (!source && process.env.JOBS_IM_ALLOW_UNCONFIGURED_BUILD === '1') return;
      try {
        if (!source) throw new Error();
        const receipt = JSON.parse(readFileSync(source, 'utf8'));
        const resource = join(node.getNodePath(), 'src/main/resources/rawfile/jobsim-frontend-build.json');
        const embedded = JSON.parse(readFileSync(resource, 'utf8'));
        if (embedded.mode !== receipt.mode || embedded.url !== receipt.url ||
            embedded.deploymentId !== receipt.deploymentId) {
          throw new Error();
        }
      } catch {
        throw new Error('Deploy JobsIM first and run the JobsIM HarmonyOS build entry with JOBS_IM_FRONTEND_BUILD_RECEIPT.');
      }
    });
  },
};

export default { system: hapTasks, plugins: [deploymentReceipt] };
