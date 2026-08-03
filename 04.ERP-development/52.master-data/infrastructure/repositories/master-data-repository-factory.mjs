import { createMasterDataFakeRepository } from "./master-data-fake-repository.mjs";

export function createMasterDataRepository(options = {}) {
  const mode = options.mode ?? "fake";

  if (mode !== "fake") {
    throw new Error(`unsupported repository mode in no-DB phase: ${mode}`);
  }

  return createMasterDataFakeRepository(options);
}
