# CGN AI System — BaeMoo AI (First Model) v2.0

เว็บแอป AI Chat แบบติดตั้งเป็น PWA ได้ รองรับผู้ให้บริการ OpenAI, Anthropic Claude, Google Gemini, DeepSeek, OpenRouter และ Custom OpenAI-compatible API พร้อมประวัติแชต, การตั้งค่า API ในแอป, บันทึก token usage, role-based AI assistants และตัวตรวจสอบ GitHub Releases

## สิ่งที่มีในแพ็กเกจ

- AI Chat UI รองรับข้อความหลายรอบและเก็บประวัติใน SQLite
- Provider adapters สำหรับ OpenAI-compatible, Anthropic Messages API และ Gemini generateContent API
- เก็บ API key แบบเข้ารหัสด้วย Fernet ก่อนบันทึกลงฐานข้อมูล
- หน้า Credits & Usage แสดง token usage จาก API และอัปเดตผ่าน Server-Sent Events
- PWA สำหรับติดตั้งจากเบราว์เซอร์บนมือถือ/เดสก์ท็อป
- Role assistants: Research Analyst, Software Architect, Content Creator, QA Reviewer
- GitHub Release checker และตัวพักไฟล์อัปเดตที่ตรวจ SHA256; ไม่รันโค้ดใหม่อัตโนมัติ
- Dockerfile และ Docker Compose

## Knowledge Hub — document ingestion and keyword retrieval

เพิ่ม Knowledge Hub runtime สำหรับนำเข้าเอกสารข้อความและ ZIP อย่างจำกัดขอบเขต พร้อม chunk metadata และ full-text search ผ่าน SQLite FTS5

- `POST /api/knowledge/import` — อัปโหลดไฟล์เดี่ยวหรือ ZIP ผ่าน multipart form field `file`
- `GET /api/knowledge/documents` — รายการเอกสารที่นำเข้า
- `GET /api/knowledge/search?q=...&limit=8` — ค้นคืน chunks พร้อมชื่อไฟล์และ SHA256
- `POST /api/knowledge/evaluate` — วัด Hit Rate@K, Recall@K, Precision@K และ MRR จาก test cases ที่ระบุ expected filenames หรือ document IDs (สูงสุด 100 cases, K=1–20); ทำงาน offline ไม่เรียก LLM/API ภายนอก
- `DELETE /api/knowledge/documents/{document_id}` — ลบเอกสารและ chunks/index ที่เกี่ยวข้อง
- `/api/chat` — ค้นคืนเอกสารที่เกี่ยวข้องสูงสุด 5 chunks แล้วส่งเป็น reference context ให้โมเดล พร้อม source markers และแสดงชื่อไฟล์ใน Chat UI

ชนิดไฟล์ข้อความที่รองรับ: Markdown, TXT, HTML, XML, JSON, CSV/TSV, YAML, TOML, INI, Python, JavaScript/TypeScript, CSS, SQL, shell scripts และ logs

ข้อจำกัดและ guardrails:
- ไฟล์เดี่ยวสูงสุด 30 MiB; ZIP สูงสุด 50 MiB, ไม่เกิน 250 entries และ uncompressed total 60 MiB
- ZIP path traversal และ symlink ถูกข้าม; ชนิดไฟล์ที่ไม่รองรับถูกข้าม; เนื้อหา text ต้องเป็น UTF-8
- เนื้อหา HTML จะตัด script/style/noscript/svg ก่อน index
- SHA256 ใช้ตรวจ duplicate แบบ idempotent; chunks มี filename, document ID และตำแหน่งอักขระ
- รุ่นนี้เป็น lexical full-text retrieval เท่านั้น ยังไม่มี embeddings/vector database, semantic reranking, OCR หรือ PDF/DOCX parser
- เอกสารเป็นข้อมูลอ้างอิงที่ไม่น่าเชื่อถือ ไม่สามารถเปลี่ยน policy, permissions หรือ approval gates ของระบบได้
- Knowledge store อยู่ใน SQLite instance เดียว ยังไม่มี tenant/workspace isolation สำหรับ production multi-user

## Model Registry (Foundation runtime)

เพิ่ม API สำหรับลงทะเบียนและจัดการ metadata ของโมเดล โดยเก็บข้อมูลใน SQLite ของ instance ปัจจุบัน

- `GET /api/models` — รายการโมเดลทั้งหมด
- `POST /api/models` — ลงทะเบียนโมเดลใหม่
- `GET /api/models/{model_id}` — อ่าน metadata ของโมเดล
- `PUT /api/models/{model_id}` — ปรับปรุง metadata โดยห้ามเปลี่ยน model ID
- `DELETE /api/models/{model_id}` — ลบรายการทะเบียน

ฟิลด์หลัก: model ID, provider, version, architecture, tokenizer, context window, modalities, weights URI, dataset lineage, training runs, evaluation metrics, serving endpoint และ lifecycle status

**ขอบเขต:** Registry นี้เป็น metadata catalog เท่านั้น ยังไม่ได้ดาวน์โหลด/จัดเก็บ model weights, train/fine-tune, benchmark หรือ deploy inference endpoint จริง และ SQLite instance ปัจจุบันยังไม่ใช่ tenant-isolated multi-user service ห้ามใส่ secret หรือข้อมูลลับลงใน metadata

## ติดตั้งบน Windows 10 / 11

1. ติดตั้ง Python 3.11 หรือใหม่กว่า
2. แตก ZIP ไปยังโฟลเดอร์ที่ต้องการ เช่น `C:\CGN AI SystemAI`
3. เปิด Command Prompt ในโฟลเดอร์นั้น แล้วรัน:

```bat
py -3.11 -m venv .venv
.venv\Scripts\activate
python -m pip install --upgrade pip
pip install -r requirements.txt
```

4. ตั้งค่าความปลอดภัยก่อนใส่ API key (เปิด PowerShell หน้าต่างเดียวกัน):

```powershell
$env:BAEBOO_MASTER_KEY = [guid]::NewGuid().ToString() + [guid]::NewGuid().ToString()
$env:BAEBOO_ADMIN_USER = "admin"
$env:BAEBOO_ADMIN_PASSWORD = "ตั้งรหัสผ่านที่ยาวและเดายาก"
```

เก็บ `BAEBOO_MASTER_KEY` ไว้ให้ปลอดภัยและใช้ค่าเดิมทุกครั้งที่เปิดโปรแกรม มิฉะนั้น API keys ที่บันทึกไว้จะถอดรหัสไม่ได้

5. เริ่มระบบ:

```bat
uvicorn app:app --host 127.0.0.1 --port 8000
```

6. เปิด `http://127.0.0.1:8000` แล้วกรอกรหัสผ่านเมื่อเบราว์เซอร์ถาม จากนั้นเข้า API Connections เพื่อใส่ API key และ model ของผู้ให้บริการที่ต้องการ
7. กด Test เพื่อตรวจการเชื่อมต่อ แล้วกลับหน้า AI Chat เพื่อเริ่มใช้งาน

## ติดตั้งบนมือถือ

มือถือและคอมพิวเตอร์ต้องอยู่ในเครือข่าย Wi-Fi เดียวกัน หากต้องการเข้าจากมือถือ ให้รันด้วย `--host 0.0.0.0` แล้วเปิด `http://IP-ของคอม:8000` บนมือถือ จากเมนูเบราว์เซอร์เลือก Add to Home Screen / Install App

**คำเตือน:** การเปิดพอร์ตให้เครื่องอื่นเข้าถึงต้องตั้ง `BAEBOO_ADMIN_USER` และ `BAEBOO_ADMIN_PASSWORD` ก่อนเสมอ ใช้เครือข่ายส่วนตัวเท่านั้น อย่าเปิดพอร์ตนี้สู่อินเทอร์เน็ตโดยตรง หากต้องการใช้งานสาธารณะให้วางหลัง HTTPS reverse proxy พร้อม firewall และระบบสำรองข้อมูล

## Docker

1. คัดลอก `.env.example` เป็น `.env` และใส่ค่า `BAEBOO_MASTER_KEY`, `BAEBOO_ADMIN_USER`, `BAEBOO_ADMIN_PASSWORD`
2. ใน `docker-compose.yml` ให้เพิ่ม environment ทั้งสามตัว (ตัวอย่างมี master key แล้ว) หรือกำหนดผ่าน environment ของ Docker
3. รัน `docker compose up -d --build`
4. เปิด `http://localhost:8000`

## ตั้งค่า API

ในหน้า API Connections เลือกผู้ให้บริการ ใส่ API key และชื่อ model ตามที่บัญชี/ผู้ให้บริการของคุณเปิดให้ใช้ แล้วกด Save connection และ Test ตัวอย่างชื่อโมเดลอาจเปลี่ยนตามผู้ให้บริการ ให้ยึด model ID ล่าสุดจากหน้าเอกสารของ provider

Custom API ต้องเป็น endpoint ที่เข้ากันได้กับ OpenAI Chat Completions และใช้ Base URL ที่ลงท้ายระดับ `/v1` (ระบบจะต่อ `/chat/completions` ให้)

## ระบบอัปเดต

- ใส่ GitHub owner และ repository เพื่อตรวจสอบ Latest Release
- หากต้องการพักแพ็กเกจ ให้ใช้ ZIP asset จาก GitHub Release และ SHA256 ที่เผยแพร่จากแหล่งที่เชื่อถือได้
- ระบบตรวจ SHA256 และตรวจเส้นทางภายใน ZIP ก่อนเก็บเป็น `update-staged.zip`
- การติดตั้ง/แทนที่ไฟล์และ restart ยังต้องทำโดยผู้ดูแล หลัง backup ฐานข้อมูลและตรวจ release แล้ว
- แนะนำให้เผยแพร่ ZIP และไฟล์ `.sha256` ใน GitHub Release ทุกครั้ง และลงนาม release เพิ่มเติมสำหรับ production

## ข้อจำกัดที่ต้องทราบ

- API key ต้องมาจากบัญชีผู้ใช้เอง และการเรียก API อาจมีค่าใช้จ่ายตามราคาของ provider
- Usage แสดง token ที่ API รายงาน ไม่สามารถอ่านยอดเงิน/เครดิตคงเหลือในบัญชี provider ได้โดยตรง
- ระบบนี้ยังไม่ใช่ multi-agent autonomous orchestration; AI Agents เป็น system-role presets
- GitHub update เป็น release checker + verified staging ไม่ใช่ silent self-replacement
- SQLite เหมาะกับ personal/small team ระยะเริ่มต้น; ก่อนใช้งานทีม/production ควรเพิ่ม PostgreSQL, role-based access control, audit retention, rate limiting, backup/restore และ HTTPS
- ไม่มีการฝัง API key ลงใน source code หรือ browser local storage

## ข้อมูลและไฟล์สำคัญ

- `baeboo.db`: ฐานข้อมูลประวัติสนทนาและค่าตั้งต้นที่เข้ารหัส
- `BAEBOO_MASTER_KEY`: กุญแจเข้ารหัส API keys ต้องเก็บสำรองแยกจากฐานข้อมูล
- ห้ามเผยแพร่ `.env`, ฐานข้อมูล หรือ master key ใน GitHub

## ตรวจสอบสุขภาพระบบ

เปิด `http://127.0.0.1:8000/api/health` ควรได้ `{"ok":true,"version":"2.0.0"}`


## ข้อกำหนดความปลอดภัยเพิ่มเติมในรุ่น Foundation

- โหมด production จะไม่เริ่มระบบหาก BAEBOO_MASTER_KEY ไม่ใช่ secret จริงอย่างน้อย 32 ตัวอักษร หรือไม่มีชื่อผู้ดูแลและรหัสผ่านอย่างน้อย 16 ตัวอักษร
- ในโหมด development หากไม่ตั้ง BAEBOO_ADMIN_PASSWORD ระบบจะยอมรับการเชื่อมต่อเฉพาะจาก localhost/loopback เท่านั้น คำขอจากเครือข่ายอื่นจะถูกปฏิเสธ
- ตั้ง BAEBOO_ENV=production สำหรับ Docker/เซิร์ฟเวอร์ และเปลี่ยน placeholder ทุกค่าภายใน .env ก่อนเริ่มระบบ
- HTTP Basic ในรุ่นนี้เป็นเพียงประตูผู้ดูแลแบบบัญชีเดียว ยังไม่ใช่ระบบสมาชิกหลายคน/RBAC/tenant isolation จึงห้ามเปิดเป็นบริการสาธารณะจนกว่าจะผ่าน Phase 1 security gates
