import { readFile } from "node:fs/promises";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const here = fileURLToPath(new URL(".", import.meta.url));
const web = join(here, "../../项目代码/大前端代码/PC／Web端代码/Web");

export const lookupPlugin = {
  name: "offline-lookup",
  setup(build) {
    // 复用正式组件，只把网络请求替换为当前文档内的查询。
    build.onResolve({ filter: /^\.\/api$/ }, ({ resolveDir }) => {
      if (resolveDir === join(web, "Src")) return { path: join(here, "lookup-api.ts") };
    });
    build.onResolve({ filter: /^\/Fonts\/SourceSans3\.ttf$/ }, () => ({
      path: join(web, "Public/Fonts/SourceSans3.ttf"),
    }));
    build.onLoad({ filter: /SourceSans3\.ttf$/ }, async ({ path }) => ({
      loader: "dataurl", contents: await readFile(path),
    }));
  },
};
