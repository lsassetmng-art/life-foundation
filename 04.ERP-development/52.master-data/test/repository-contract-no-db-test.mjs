import {
  MASTER_DATA_REPOSITORY_METHODS,
  createNoDbRepositoryContract,
  assertMasterDataRepositoryShape
} from "../infrastructure/repositories/master-data-repository-contract.mjs";

const fakeRepository = Object.fromEntries(
  MASTER_DATA_REPOSITORY_METHODS.map((method) => [method, async () => ({ ok: true, method })])
);

const contract = createNoDbRepositoryContract();

if (contract.dbConnection !== false) {
  throw new Error("contract must not open DB connection");
}

if (contract.dbMutation !== false) {
  throw new Error("contract must not mutate DB");
}

assertMasterDataRepositoryShape(fakeRepository);

console.log("PASS_MASTER_DATA_REPOSITORY_CONTRACT_NO_DB");
