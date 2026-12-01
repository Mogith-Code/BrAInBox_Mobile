# Demo content review checklist

All demo AI content in `apps/mobile/assets/demo/` was **written by Claude Code** (`"source": "authored"`).
None of it is AI output captured from this app's pipelines, and **none of it has been checked by a
Biology teacher**. Every item is `"reviewed": false`. Only a human reviewer may change that.

Why it is authored and not captured: capturing needs the ai_service with a Gemini key and a
disposable database. The only configured database on the build machine was a shared remote one,
which the task forbids, so capture was not attempted.

## How to review

1. Open the file, read the item, fix anything wrong directly in the JSON.
2. Set `"reviewed": true` on the item when you are satisfied.
3. Tick the box below and add your initials.
4. Run the seed test after edits: `cd apps/mobile; flutter test test/app/demo/demo_seed_test.dart`
   (it checks ids, topic codes, single valid MCQ answers, rubric totals and images).

Rules: do not add textbook page numbers or citations you cannot verify. Do not paste
copyrighted text or third-party images.

## Coverage

| File | Notes (full + short) | MCQs | Structured | Essay | Ask answers | Upload summaries | Visuals |
|---|---|---|---|---|---|---|---|
| `units/u1.json` Introduction to Biology | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u2.json` Chemical and Cellular Basis of Life | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u3.json` Evolution and Diversity | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u4.json` Plant Form and Function | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u5.json` Animal Form and Function | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u6.json` Genetics | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u7.json` Molecular Biology and rDNA | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u8.json` Environmental Biology | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u9.json` Microbiology | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `units/u10.json` Applied Biology | 3 | 25 | 4 | 2 | 5 | 1 | 2 |
| `viva.json` polished viva examples | – | – | 2 | 1 | – | 3 | 5 |
| **Total** | **30** | **250** | **42** | **21** | **50** | **13** | **25** |

`viva.json` also holds the OCR sample (`ocr`) and good / partial / poor sample answers for
the three viva questions `demo-viva-1` (aerobic respiration), `demo-viva-2` (urine formation)
and `demo-viva-3` (dihybrid cross).

## Checklist

Review the viva items first. They are what examiners will see.

### Priority 1: viva items
- [ ] `viva.json` → `written` `demo-viva-1`, `-2`, `-3`: stems, model answers, rubric points and keywords
- [ ] `viva.json` → `samples` (good / partial / poor) read naturally and score in that order
- [ ] `viva.json` → `ocr.text` matches the picture `ocr/handwritten_answer.png`
- [ ] `viva.json` → 3 upload summaries (photosynthesis, nerve impulses, protein synthesis)
- [ ] `viva.json` → 5 visuals (photosynthesis, synapse, mitosis vs meiosis, carbon cycle, DNA replication): open each PNG in `visuals/viva_*.png`
- [ ] Ask answers used in the runbook script: `demo-ask-u2-1` (osmosis), `demo-ask-u6-*` (genetics)
- [ ] Notes for `bio-6.1` Mendelian inheritance (`demo-note-u6-1`) and `bio-2.8` membranes (`demo-note-u2-1`)

### Priority 2: every unit (one box per unit and content type)
| Unit | Notes | MCQs | Written + rubrics | Ask | Upload | Visuals |
|---|---|---|---|---|---|---|
| 1 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 2 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 3 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 4 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 5 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 6 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 7 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 8 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 9 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |
| 10 | [ ] | [ ] | [ ] | [ ] | [ ] | [ ] |

## Items flagged for a closer look

These are written in good faith but need a teacher to confirm level, wording or local detail:

- **Ask answer sources.** Each Ask answer cites only its syllabus topic, for example
  "A/L Biology syllabus (2025), topic 2.8: Cell membrane and membrane transport". This is a
  real topic in `data/syllabus/learn_biology_2025.json`, but it is **not** an approved book page.
  No page numbers were added because none could be verified. If the team has the approved
  books ingested, replace these with real `{title, page}` references or remove them.
- `demo-mcq-u2-01`..`25` and Unit 2 notes: A/L depth of the Calvin cycle and respiration (ATP yields deliberately not stated).
- `demo-mcq-u3-16`, `-17` (Protista examples), `demo-mcq-u3-21` (gymnosperm examples Cycas / Pinus).
- `demo-mcq-u5-10` (pulmonary vein wording), `demo-mcq-u5-25` (knee as a hinge joint, a simplification).
- `demo-mcq-u6-17`, `-18` (sex-linked genotypes are plain text such as `XCXc`, because superscripts cannot be shown in options).
- Unit 8 Sri Lanka items: `demo-mcq-u8-15` (mangroves), `-16` (Sinharaja as lowland rainforest).
- Unit 10: `demo-mcq-u10-14` (Culex as the main filariasis vector in Sri Lanka), `-20` (pasteurisation 72 °C for 15 s),
  `demo-mcq-u10-25` and Ask `demo-ask-u10-5` (emerging technology wording).
- Written rubrics use simple **keyword coverage**. A correct answer in unusual words can score
  lower than it should. Keywords may need synonyms (for example "ADH" and "antidiuretic hormone").
- Visuals are **schematic flow charts and tables**, drawn by a script, not anatomical drawings.
  Check that each arrow order is correct (nitrogen cycle, heart path, nephron stages).
- The nitrogen cycle visual shows fixation → ammonium → nitrite → nitrate → denitrification as one loop. Real cycles branch (plants take up nitrate and ammonium).
