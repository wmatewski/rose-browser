import {copyFile,mkdir} from "node:fs/promises";
import {dirname,resolve} from "node:path";
import {fileURLToPath} from "node:url";
const root=resolve(dirname(fileURLToPath(import.meta.url)),"../..");
const destination=resolve(root,"landingpage/public/install.sh");
await mkdir(dirname(destination),{recursive:true});
await copyFile(resolve(root,"installer/install.sh"),destination);
