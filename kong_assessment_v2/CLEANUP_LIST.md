# Cleanup list for the current Mac folder (~/Desktop/kong_assessment)

v2 drops the local-Docker backup, mock LLM and local Kong 3.16 path. Only the Konnect
demo and the interview material remain.

| File in the current Mac folder | Decision | Why / replaced by |
|---|---|---|
| APEXTRANS_PLAN.md | **Replace** | `interview/APEXTRANS_PLAN.md` (local-backup line removed) |
| BUILD_GUIDE.md | **Remove** | local Docker build guide (Kong 3.16 + mock LLM) |
| BUILD_GUIDE_v2.md | **Replace** | superseded by `ApexTrans_Demo_Runbook.html` (skim it once for personal notes before deleting) |
| CLARIFYING_QUESTIONS.md | **Remove** | questions already answered |
| DEMO_SCRIPT.md | **Replace** | `ApexTrans_Demo_Runbook.html` + `demo.sh` |
| DEMO_SCRIPT_LOCAL_BACKUP.md | **Remove** | local backup demo |
| Kong_ApexTrans_Prep.pdf | **Keep (optional)** | interview reference; 2 pages mention the old local backup, ignore those |
| Kong_ApexTrans_Walkthrough.mp4 | **Remove** | made before your real run; shows illustrative screens + local backup |
| PLAN.md | **Remove** | older first-round plan |
| PLATFORM_BREADTH.md | **Keep** | moved to `interview/PLATFORM_BREADTH.md` (Q&A breadth) |
| QA_PREP.md | **Keep** | `interview/QA_PREP.md` |
| README.md | **Replace** | new `README.md` |
| SLIDE_CONTENT.md | **Keep** | `interview/SLIDE_CONTENT.md` |
| SLIDE_CONTENT.pdf | **Keep (optional)** | print copy of the slide text |
| TEST_RESULTS.md | **Remove** | local mock-LLM test transcript |
| chatbot/index.html | **Remove** | local chatbot UI for the mock stack |
| config/docker-compose.yml | **Remove** | local Kong stack |
| config/kong.yml | **Remove** | local decK config |
| config/konnect/apextrans-kongctl.yaml | **Replace** | split into `konnect/apextrans-kongctl*.yaml` (one per demo) |
| config/mock-llm/default.conf | **Remove** | mock LLM |
| config/smoke-test.sh | **Remove** | local stack test |
| config/stage.sh | **Remove** | local stack staging |
| config/steps/1-guardrails.yml … 5-multi-model.yml | **Remove** | local stack stages |
| visuals/apextrans_architecture.png | **Keep** | `interview/visuals/apextrans_architecture.png` (slide 4) |
| visuals/chatbot_mock_demo.png | **Remove** | mock chatbot screenshot |

## Simplest way to switch (keeps a backup, deletes nothing)
```bash
cd ~/Desktop
mv kong_assessment kong_assessment_OLD          # archive; delete it after the interview
unzip ~/Downloads/kong_assessment_v2.zip        # creates kong_assessment_v2/
mv kong_assessment_v2 kong_assessment
```
