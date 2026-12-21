import { useEffect, useState } from "react"
import type { FormEvent } from "react"
import { api } from "./api"
import type { Exam, ExamDetail, Question, Stats } from "./api"

type Page = "list" | "import" | "detail" | "stats"
const navItems = [
  { page: "list" as const, label: "Danh sách đề thi", icon: "▤" },
  { page: "import" as const, label: "Import đề thi", icon: "↑" },
  { page: "stats" as const, label: "Thống kê", icon: "▥" },
]

function Status({ published }: { published: boolean }) {
  return <span className={published ? "badge published" : "badge draft"}><span className="status-dot" />{published ? "Đã xuất bản" : "Bản nháp"}</span>
}
function message(e: unknown) { return e instanceof Error ? e.message : String(e) }
function formatScore(n: number) {
  return Number.isFinite(n) ? new Intl.NumberFormat("vi-VN", { maximumFractionDigits: 2 }).format(n) : "0"
}

export function TeacherApp() {
  const [page, setPage] = useState<Page>("list")
  const [exams, setExams] = useState<Exam[]>([])
  const [loading, setLoading] = useState(true)
  const [busy, setBusy] = useState(false)
  const [notice, setNotice] = useState<{ type: "success" | "error"; text: string } | null>(null)
  const [detail, setDetail] = useState<ExamDetail | null>(null)
  const [part, setPart] = useState(5)
  const [qId, setQId] = useState<number | null>(null)
  const [draft, setDraft] = useState<Question | null>(null)
  const [file, setFile] = useState<File | null>(null)
  const [dragging, setDragging] = useState(false)
  const [statsId, setStatsId] = useState<number | null>(null)
  const [stats, setStats] = useState<Stats | null>(null)
  const [search, setSearch] = useState("")
  const [filter, setFilter] = useState("all")
  const [sideOpen, setSideOpen] = useState(false)

  function fail(e: unknown) { setNotice({ type: "error", text: message(e) }) }
  function success(text: string) { setNotice({ type: "success", text }) }
  async function loadList() {
    setLoading(true)
    try { setExams(await api.list()) } catch (e) { fail(e) }
    finally { setLoading(false) }
  }
  useEffect(() => { void loadList() }, [])

  function navigate(next: Page) {
    setPage(next); setNotice(null); setSideOpen(false)
    if (next === "list") void loadList()
    if (next === "stats") {
      const id = statsId ?? exams[0]?.id
      if (id != null) void loadStats(id)
      else setStats(null)
    }
  }
  async function openExam(id: number) {
    setBusy(true); setNotice(null)
    try {
      const value = await api.get(id)
      setDetail(value); setPart(5)
      const first = value.questions.find(q => q.part === 5) ?? value.questions[0]
      setPart(first?.part ?? 5); setQId(first?.id ?? null); setDraft(null)
      setPage("detail")
    } catch(e) { fail(e) } finally { setBusy(false) }
  }
  async function doImport(e: FormEvent) {
    e.preventDefault()
    if (!file) return
    setBusy(true); setNotice(null)
    try {
      const exam = await api.import(file)
      setFile(null)
      setPage("list")
      await loadList()
      success(`Import đề thi thành công: ${exam.title} (${exam.question_count} câu hỏi).`)
    } catch (e) { fail(e) } finally { setBusy(false) }
  }
  function selectFile(selected: File | null) {
    if (!selected) return
    if (!selected.name.toLowerCase().endsWith(".docx")) { setFile(null); fail(new Error("Chỉ chấp nhận file Word (.docx).")); return }
    setFile(selected); setNotice(null)
  }
  async function publish(exam: Exam) {
    if (exam.is_published || !window.confirm(`Xuất bản đề “${exam.title}” để sinh viên có thể làm bài? Đề đang mở trước đó sẽ chuyển về bản nháp.`)) return
    setBusy(true); setNotice(null)
    try {
      await api.publish(exam.id)
      setExams(old => old.map(item => ({ ...item, is_published: item.id === exam.id })))
      setDetail(old => old ? { ...old, is_published: old.id === exam.id } : old)
      success("Xuất bản đề thi thành công.")
    } catch (e) { fail(e) } finally { setBusy(false) }
  }
  async function loadStats(id: number) {
    setStatsId(id); setStats(null); setBusy(true); setNotice(null)
    try { setStats(await api.stats(id)) } catch (e) { fail(e) }
    finally { setBusy(false) }
  }
  function selectPart(n: number) {
    if (draft && !window.confirm("Hủy các thay đổi chưa lưu?")) return
    setPart(n); setQId(detail?.questions.find(q => q.part === n)?.id ?? null); setDraft(null)
  }
  function selectQuestion(id: number) {
    if (draft && !window.confirm("Hủy các thay đổi chưa lưu?")) return
    setQId(id); setDraft(null)
  }
  async function saveQuestion(e: FormEvent) {
    e.preventDefault()
    if (!detail || !draft) return
    if ((draft.part !== 6 && !draft.text.trim()) || draft.options.length !== 4 || draft.options.some(o => !o.text.trim())) {
      fail(new Error("Cần đủ nội dung câu hỏi và 4 phương án hợp lệ.")); return
    }
    setBusy(true); setNotice(null)
    try {
      await api.edit(detail.id, draft)
      const updated = await api.get(detail.id)
      setDetail(updated); setDraft(null); success("Đã lưu thay đổi câu hỏi.")
    } catch(e) { fail(e) } finally { setBusy(false) }
  }

  const publishedCount = exams.filter(e => e.is_published).length
  const visible = exams.filter(e => (filter === "all" || (filter === "published" ? e.is_published : !e.is_published)) && e.title.toLocaleLowerCase().includes(search.toLocaleLowerCase()))
  const questions = detail?.questions.filter(q => q.part === part) ?? []
  const question = questions.find(q => q.id === qId) ?? questions[0]
  const group = detail?.groups.find(g => g.id === question?.group_id)
  const position = questions.findIndex(q => q.id === question?.id)
  const current = draft ?? question

  return <div className="shell">
    <button className="show-mobile mobile-menu" aria-label="Mở menu" onClick={() => setSideOpen(!sideOpen)}>☰</button>
    <aside className={`sidebar ${sideOpen ? "open" : ""}`}>
      <div className="brand"><div className="brand-mark">TR</div><div><strong>TOEIC Reading</strong><small>Quản lý kỳ thi</small></div></div>
      <nav aria-label="Menu chính">
        {navItems.map(item => <button key={item.page} className={`nav-link ${page === item.page || (page === "detail" && item.page === "list") ? "active" : ""}`} onClick={() => navigate(item.page)}>
          <span className="nav-symbol">{item.icon}</span>{item.label}
        </button>)}
      </nav>
      <div className="side-profile"><div className="avatar">GV</div><div><strong>Giảng viên</strong><small>Quản lý TOEIC</small></div></div>
    </aside>
    <main className="workspace">
      <header className="topbar"><span>Trang quản lý <span className="crumb">/</span> {page === "list" || page === "detail" ? "Danh sách đề thi" : page === "import" ? "Import đề thi" : "Thống kê"}</span><span className="role"><span className="status-dot" />Giảng viên</span></header>
      <div className="content">
        {notice && <div className={`notice ${notice.type}`} role={notice.type === "error" ? "alert" : "status"}><span>{notice.text}</span><button aria-label="Đóng thông báo" onClick={() => setNotice(null)}>×</button></div>}
        {page === "list" && <>
          <div className="page-heading"><div><h1>Danh sách đề thi</h1><p>Quản lý đề thi TOEIC Reading và xuất bản cho sinh viên.</p></div><button className="btn primary" onClick={() => navigate("import")}>+ Import đề thi</button></div>
          <div className="metrics">
            <Metric icon="▤" label="Tổng số đề thi" value={exams.length} />
            <Metric icon="✓" label="Đã xuất bản" value={publishedCount} tone="green" />
            <Metric icon="◷" label="Bản nháp" value={exams.length - publishedCount} tone="orange" />
          </div>
          <section className="panel">
            <div className="panel-head"><h2>Đề thi TOEIC</h2><button className="btn subtle small" disabled={loading} onClick={() => void loadList()}>↻ Làm mới</button></div>
            <div className="toolbar"><input className="search" type="search" placeholder="Tìm tên đề thi..." aria-label="Tìm đề thi" value={search} onChange={e => setSearch(e.target.value)} /><select aria-label="Lọc trạng thái" value={filter} onChange={e => setFilter(e.target.value)}><option value="all">Tất cả trạng thái</option><option value="published">Đã xuất bản</option><option value="draft">Bản nháp</option></select></div>
            <div className="table-scroll"><table><thead><tr><th>Tên đề thi</th><th>Số câu</th><th>Thời gian</th><th>Trạng thái</th><th>Thao tác</th></tr></thead><tbody>
              {visible.map(exam => <tr key={exam.id}><td><strong>{exam.title}</strong><small className="table-note">TOEIC Reading</small></td><td>{exam.question_count} câu</td><td>{exam.duration} phút</td><td><Status published={exam.is_published} /></td><td><div className="actions"><button className="btn subtle small" disabled={busy} onClick={() => void openExam(exam.id)}>Xem / Sửa</button>{!exam.is_published && <button className="btn primary small" disabled={busy} onClick={() => void publish(exam)}>Xuất bản</button>}<button className="btn ghost small" disabled={busy} onClick={() => { setPage("stats"); void loadStats(exam.id) }}>Thống kê</button></div></td></tr>)}
            </tbody></table></div>
            {loading ? <div className="empty">Đang tải danh sách...</div> : visible.length === 0 && <div className="empty"><div className="empty-symbol">▤</div><strong>{exams.length === 0 ? "Chưa có đề thi" : "Không tìm thấy đề thi"}</strong><p>{exams.length === 0 ? "Import file Word để tạo đề thi đầu tiên." : "Thử thay đổi từ khóa hoặc bộ lọc."}</p>{exams.length === 0 && <button className="btn primary" onClick={() => navigate("import")}>Import đề thi</button>}</div>}
          </section>
        </>}
        {page === "import" && <>
          <div className="page-heading"><div><h1>Import đề thi</h1><p>Đọc đề thi từ file Word đã chuẩn hóa theo bộ tags.</p></div><button className="btn subtle" onClick={() => navigate("list")}>← Quay lại</button></div>
          <form className="panel upload-panel" onSubmit={doImport}>
            <div className="panel-head"><h2>Tải lên file Word</h2></div>
            <div className="upload-body">
              <div className={`dropzone ${dragging ? "dragging" : ""}`} onDragOver={e => { e.preventDefault(); setDragging(true) }} onDragLeave={() => setDragging(false)} onDrop={e => { e.preventDefault(); setDragging(false); selectFile(e.dataTransfer.files[0]); }}>
                <div className="upload-icon">↑</div>
                <strong>{file ? file.name : "Kéo thả file đề thi vào đây"}</strong>
                <p>{file ? `${(file.size / 1024).toFixed(1)} KB` : "Hoặc chọn file từ máy tính của bạn"}</p>
                <label className="btn subtle file-label">Chọn file .docx<input type="file" accept=".docx,application/vnd.openxmlformats-officedocument.wordprocessingml.document" onChange={e => { selectFile(e.target.files?.[0] ?? null); e.target.value = "" }} /></label>
                {file && <button type="button" className="link-button" onClick={() => setFile(null)}>Bỏ chọn file</button>}
              </div>
              <div className="info-box"><strong>Yêu cầu định dạng</strong><ul><li>File Word .docx với bộ tags đúng quy ước.</li><li>Đủ 100 câu từ câu 101 đến 200, mỗi câu có 4 phương án.</li><li>Có đáp án đúng, gợi ý và thông tin bài đọc Part 6/7.</li><li>Nếu có lỗi, toàn bộ đề thi sẽ không được import.</li></ul></div>
            </div>
            <div className="panel-footer"><button type="button" className="btn subtle" onClick={() => navigate("list")}>Hủy</button><button type="submit" className="btn primary" disabled={!file || busy}>{busy ? "Đang import..." : "Import đề thi"}</button></div>
          </form>
        </>}
        {page === "detail" && detail && <>
          <div className="page-heading"><div><button className="link-button back" onClick={() => navigate("list")}>← Danh sách đề thi</button><h1>{detail.title}</h1><div className="detail-meta"><span>{detail.question_count} câu hỏi</span><span>·</span><span>{detail.duration} phút</span><Status published={detail.is_published} /></div></div><div className="actions">{!detail.is_published && <button className="btn primary" disabled={busy} onClick={() => void publish(detail)}>Xuất bản</button>}<button className="btn subtle" onClick={() => {setPage("stats"); void loadStats(detail.id)}}>Thống kê</button></div></div>
          <div className="panel">
            <div className="tabs" role="tablist" aria-label="Các Part">{[5,6,7].map(n => <button role="tab" aria-selected={part === n} className={part===n?"selected":""} key={n} onClick={() => selectPart(n)}>Part {n} <span>{detail.questions.filter(q=>q.part===n).length}</span></button>)}</div>
            <div className="exam-content">
              <aside className="question-nav"><h3>Danh sách câu hỏi</h3><p>Part {part} · {questions.length} câu</p><div className="number-grid">{questions.map(q => <button key={q.id} className={question?.id === q.id ? "selected" : ""} onClick={() => selectQuestion(q.id)}>{q.number}</button>)}</div></aside>
              <section className="question-content">
                <div className="question-layout">
                {group && <div className="reading"><h3>Bài đọc {group.label}</h3>{group.reading.map((block,i) => block.type === "image" ? <img key={i} src={block.content} alt={`Hình ảnh bài đọc ${group.label} - ${i+1}`} /> : <p key={i}>{block.content}</p>)}</div>}
                {current && question && <form onSubmit={saveQuestion}>
                  <div className="question-heading"><div><span className="eyebrow">PART {part}</span><h2>Câu {question.number}</h2></div>{!draft && <button type="button" className="btn subtle small" onClick={() => setDraft({ ...question, options: question.options.map(o => ({ ...o })) })}>Chỉnh sửa</button>}</div>
                  {draft ? <label className="edit-field">Nội dung câu hỏi<textarea value={draft.text ?? ""} rows={3} onChange={e => setDraft({...draft,text:e.target.value})} /></label> : <p className="question-text">{current.text || `Câu ${current.number}: Chọn đáp án phù hợp với bài đọc trên.`}</p>}
                  <div className="options">{current.options.map((option,index)=> <div className={`option ${current.correct===option.key ? "correct" : ""}`} key={option.key}><span className="letter">{option.key}</span>{draft ? <input aria-label={`Phương án ${option.key}`} value={option.text} onChange={e=>setDraft({...draft, options:draft.options.map((o,i)=>i===index?{...o,text:e.target.value}:o)})}/> : <span className="option-text">{option.text}</span>}{!draft && current.correct === option.key && <span className="correct-label">✓ Đáp án đúng</span>}</div>)}</div>
                  {draft ? <><label className="edit-field">Đáp án đúng<select value={draft.correct} onChange={e=>setDraft({...draft, correct:e.target.value})}>{draft.options.map(o=> <option key={o.key} value={o.key}>{o.key}</option>)}</select></label><label className="edit-field">Gợi ý<textarea rows={3} value={draft.hint ?? ""} onChange={e=>setDraft({...draft,hint:e.target.value})}/></label><div className="actions end"><button className="btn subtle" type="button" onClick={()=>setDraft(null)}>Hủy</button><button type="submit" className="btn primary" disabled={busy}>{busy?"Đang lưu...":"Lưu thay đổi"}</button></div></> : <div className="hint"><strong>Gợi ý</strong><p>{current.hint || "Chưa có gợi ý."}</p></div>}
                  <div className="shuffle"><span>Đảo câu hỏi: {current.shuffle_question ? "Có" : "Không"}</span><span>Đảo đáp án: {current.shuffle_answer ? "Có" : "Không"}</span></div>
                </form>}
                {!current && <div className="empty">Part này chưa có câu hỏi.</div>}
                </div>
                <div className="pagination"><button className="btn subtle" disabled={position<=0} onClick={()=>selectQuestion(questions[position-1].id)}>← Câu trước</button><span>{Math.max(position+1,0)} / {questions.length}</span><button className="btn subtle" disabled={position<0||position>=questions.length-1} onClick={()=>selectQuestion(questions[position+1].id)}>Câu tiếp →</button></div>
              </section>
            </div>
          </div>
        </>}
        {page === "stats" && <>
          <div className="page-heading"><div><h1>Thống kê kết quả</h1><p>Theo dõi kết quả làm bài của sinh viên theo từng đề thi.</p></div><button className="btn subtle" onClick={()=>navigate("list")}>← Danh sách đề</button></div>
          <div className="stats-select"><label htmlFor="exam-select">Chọn đề thi</label><select id="exam-select" value={statsId ?? ""} onChange={e=>void loadStats(Number(e.target.value))}><option value="" disabled>Chọn đề thi</option>{exams.map(exam=><option key={exam.id} value={exam.id}>{exam.title}</option>)}</select><button className="btn subtle" disabled={busy||statsId==null} onClick={()=>statsId!=null&&void loadStats(statsId)}>↻ Làm mới</button></div>
          <div className="metrics two"><Metric icon="▥" label="Số lượt thi" value={stats?.attempt_count ?? "—"} /><Metric icon="✓" label="Điểm trung bình" value={stats ? formatScore(stats.average_score) : "—"} tone="green" /></div>
          <section className="panel"><div className="panel-head"><h2>Top 10 câu hỏi bị trả lời sai nhiều nhất</h2></div>{busy ? <div className="empty">Đang tải dữ liệu...</div> : !stats || stats.top_wrong.length===0 ? <div className="empty"><div className="empty-symbol">▥</div><strong>Chưa có dữ liệu câu sai</strong><p>Kết quả cập nhật sau khi sinh viên nộp bài.</p></div> : <div className="table-scroll"><table><thead><tr><th>#</th><th>Câu hỏi</th><th>Nội dung</th><th>Số lượt sai</th></tr></thead><tbody>{stats.top_wrong.slice(0,10).map((item,i)=><tr key={item.number}><td>{i+1}</td><td><strong>Câu {item.number}</strong></td><td>{item.text || `Câu ${item.number}`}</td><td><div className="bar-cell"><div className="bar-track"><div className="bar-fill" style={{width:`${Math.max(0,Math.min(100,item.wrong_count/Math.max(...stats.top_wrong.map(x=>x.wrong_count),1)*100))}%`}} /></div><strong>{item.wrong_count}</strong></div></td></tr>)}</tbody></table></div>}</section>
        </>}
      </div>
    </main>
  </div>
}

function Metric({ icon, label, value, tone="blue" }: {icon:string;label:string;value:number|string;tone?:string}) {
  return <div className="metric"><div className={`metric-icon ${tone}`}>{icon}</div><div><small>{label}</small><strong>{value}</strong></div></div>
}
