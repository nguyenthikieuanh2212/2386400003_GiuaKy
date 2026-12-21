import { StrictMode } from "react"
import ReactDOM from "react-dom/client"
import { TeacherApp } from "./teacher/TeacherApp"
import "./teacher/teacher.css"

ReactDOM.createRoot(document.getElementById("root")!).render(
  <StrictMode><TeacherApp /></StrictMode>,
)
