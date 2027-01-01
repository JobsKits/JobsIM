import { readFile } from "node:fs/promises";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const here = fileURLToPath(new URL(".", import.meta.url));
const web = join(here, "../../项目代码/大前端代码/PC／Web端代码/Web");

// 只在预览构建中替换数据边界，工作台、各分区及样式继续从本期 Web 源码打包。
export const adminPlugin = {
  name: "offline-admin",
  setup(build) {
    build.onResolve({ filter: /^\.\/(api|AuthSession)$/ }, ({ resolveDir }) => {
      if (resolveDir === join(web, "Src")) return { path: join(here, "admin-api.ts") };
    });
    build.onResolve({ filter: /^\/Fonts\/SourceSans3\.ttf$/ }, () => ({
      path: join(web, "Public/Fonts/SourceSans3.ttf"),
    }));
    build.onLoad({ filter: /SourceSans3\.ttf$/ }, async ({ path }) => ({
      loader: "dataurl", contents: await readFile(path),
    }));
    build.onLoad({ filter: /AdminWorkspace\.tsx$/ }, async ({ path }) => {
      const code = await readFile(path, "utf8");
      const logo = await readFile(join(web, "Public/Logo.svg"), "base64");
      return {
        loader: "tsx",
        contents: code.replace('src="/Logo.svg"', 'src="data:image/svg+xml;base64,' + logo + '"')
          .replace('href="/"', 'href="#admin-section-workbench"'),
      };
    });
  },
};
