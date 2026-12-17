import { defineConfig } from "vitest/config";

export default defineConfig({
  test: {
    // 所有測試共用同一個模擬器，依序執行才不會互相清掉資料
    fileParallelism: false,
    testTimeout: 15000,
  },
});
