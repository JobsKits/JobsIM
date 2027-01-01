import { describe, expect, it } from '@ohos/hypium';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { Demo } from 'jobs_mobile_db';

export default function jobsMobileDBTest(): void {
  describe('JobsMobileDBIsolation', () => {
    it('offlineMessageCanBeReopenedAndConfirmedTwice', 0, async () => {
      const context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext();
      const directory = context.cacheDir + '/jmdb-test-' + util.generateRandomUUID();
      fileIo.mkdirSync(directory);
      try {
        const history = await Demo.execute(directory, 'A', 'seed');
        expect(history.count).assertEqual(1000);
        const queued = await Demo.execute(directory, 'A', 'send');
        expect(queued.pending).assertEqual(1);
        const reopened = await Demo.execute(directory, 'A', 'reopen');
        expect(reopened.verified).assertTrue();
        expect(reopened.pending).assertEqual(1);
        const confirmed = await Demo.execute(directory, 'A', 'ack');
        expect(confirmed.verified).assertTrue();
        expect(confirmed.pending).assertEqual(0);
        expect(confirmed.sent).assertEqual(1);
        expect(confirmed.count).assertEqual(1001);
        const other = await Demo.execute(directory, 'B', 'status');
        expect(other.count).assertEqual(0);
      } finally {
        fileIo.rmdirSync(directory);
      }
    });
  });
}
