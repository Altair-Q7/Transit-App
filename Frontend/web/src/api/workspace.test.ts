import { describe, expect, it } from "vitest";
import { adaptWorkspace } from "./workspace";
import { workspace } from "./testFixtures";

describe("saved vehicle document checklists", () => {
  it("keeps missing required upload slots when a persisted draft has no documents", () => {
    const data = workspace();
    data.vehicles[0].status = "Draft";
    data.documents = [];
    const [vehicle] = adaptWorkspace(data).buses;
    expect(vehicle.docs).toEqual([
      {
        type: "Insurance",
        number: "",
        issue: "",
        expiry: "",
        file: "",
        status: "Not Uploaded",
      },
    ]);
  });

  it("retains current uploads once and exposes requirements with only superseded versions", () => {
    const data = workspace();
    data.school.mandatoryDocumentTypes.push("Registration certificate");
    data.documents.push({
      ...data.documents[0],
      id: "doc-old",
      name: "Registration certificate",
      status: "Superseded",
    });
    const [vehicle] = adaptWorkspace(data).buses;
    expect(vehicle.docs.map((doc) => [doc.type, doc.status])).toEqual([
      ["Insurance", "Verified"],
      ["Registration certificate", "Not Uploaded"],
    ]);
    expect(vehicle.docs[0].id).toBe("doc-real");
  });
});
