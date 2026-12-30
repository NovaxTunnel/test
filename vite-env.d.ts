/// <reference types="vite/client" />
declare module "*.zip?url&inline" {
  const dataUrl: string;
  export default dataUrl;
}
