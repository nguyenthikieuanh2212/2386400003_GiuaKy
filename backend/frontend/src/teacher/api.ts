export type Exam = {
  id: number
  title: string
  duration: number
  question_count: number
  is_published: boolean
}

export type Option = { key: string; text: string }
export type Question = {
  id: number
  number: number
  part: number
  group_id: number | null
  text: string
  options: Option[]
  correct: string
  hint: string
  shuffle_question: boolean
  shuffle_answer: boolean
}
export type Group = {
  id: number
  part: number
  label: string
  reading: { type: "text" | "image"; content: string }[]
}
export type ExamDetail = Exam & {
  groups: Group[]
  questions: Question[]
}
export type Stats = {
  attempt_count: number
  average_score: number
  top_wrong: { number: number; text: string; wrong_count: number }[]
}

async function request<T>(path: string, init?: RequestInit): Promise<T> {
  const res = await fetch("/api/v1" + path, init)
  if (!res.ok) {
    let message = `Lỗi kết nối (${res.status})`
    try {
      const data = await res.json()
      if (typeof data.detail === "string") message = data.detail
      else if (data.detail) message = Array.isArray(data.detail)
        ? data.detail.map((item: { msg?: string }) => item.msg ?? JSON.stringify(item)).join("; ")
        : JSON.stringify(data.detail)
      else if (data.message) message = data.message
    } catch { /* server error without JSON */ }
    throw new Error(message)
  }
  return res.json()
}

export const api = {
  list: () => request<Exam[]>("/exams"),
  import: (file: File) => {
    const body = new FormData()
    body.append("file", file)
    return request<Exam>("/exams/import", { method: "POST", body })
  },
  get: (id: number) => request<ExamDetail>(`/exams/${id}`),
  edit: (id: number, q: Question) => request<Question>(`/exams/${id}/questions/${q.id}`, {
    method: "PUT",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      text: q.text, options: q.options, correct: q.correct, hint: q.hint,
    }),
  }),
  publish: (id: number) => request<Exam>(`/exams/${id}/publish`, { method: "POST" }),
  stats: (id: number) => request<Stats>(`/exams/${id}/stats`),
}
