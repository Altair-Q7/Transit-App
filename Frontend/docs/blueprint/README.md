# Application blueprint

Open `Sarathy-Application-Blueprint.docx` for the editable, 17-page blueprint. It covers the entire application, procedures used to build it, practical development/hosting/recovery steps, dated evidence and the remaining completion gates. All 17 rendered pages were visually inspected on 5 December 2026.

This document was completed **before** the next development steps, as requested. It records that starting baseline. The [live development checklist](../development-checklist.md) and [connected verification record](../../../Backend/docs/verification.md) record subsequent fixes and checks; use those for the newest readiness status.

`build_blueprint.py` is the readable authoring source. It uses `python-docx` and Graphviz; the two `.dot` files define the diagrams. Regenerate from the repository root with the configured document Python runtime:

```bash
python Frontend/docs/blueprint/build_blueprint.py
```

After changes, render the Word document and visually inspect every page before sharing it. Internal render images and the intermediate PDF remain under ignored `Frontend/qa/artifacts/`, separate from the requested Word deliverable. Never place credentials or personal GPS traces in the blueprint.
