import os
import json
import google.generativeai as genai

class AiService:
    @staticmethod
    def get_gemini_model():
        api_key = os.getenv("GEMINI_API_KEY", "")
        if not api_key or api_key.startswith("YOUR_") or api_key == "":
            return None
        try:
            genai.configure(api_key=api_key)
            return genai.GenerativeModel("gemini-1.5-flash")
        except Exception as e:
            print("Failed to initialize Google Gemini API SDK:", e)
            return None

    @staticmethod
    async def generate_quiz(subject: str, topic: str) -> list:
        model = AiService.get_gemini_model()
        
        prompt = f"""You are a professional educational assistant. Create a high-quality 5-question multiple-choice quiz about "{topic}" in the subject of "{subject}".
Return ONLY a valid JSON array of question objects, with no markdown formatting, no code blocks, and no extra text.
The JSON structure must be exactly:
[
  {{
    "question": "The question text here?",
    "options": ["Option A", "Option B", "Option C", "Option D"],
    "correctAnswer": "Option A",
    "explanation": "Brief explanation of why the answer is correct."
  }}
]"""

        if not model:
            print("No Gemini API Key found or configured. Returning mock quiz data.")
            return AiService.get_mock_quiz(subject, topic)

        try:
            # We run synchronously using genai library
            response = model.generate_content(prompt)
            text = response.text or ""
            
            # Clean markdown JSON wrapping if present
            clean_json = text.replace("```json", "").replace("```", "").strip()
            return json.loads(clean_json)
        except Exception as error:
            print("Gemini API Error in generate_quiz:", error)
            return AiService.get_mock_quiz(subject, topic)

    @staticmethod
    async def generate_lesson_plan(subject: str, topic: str, grade: str) -> dict:
        model = AiService.get_gemini_model()
        prompt = f"""Create a structured lesson plan for "{topic}" in "{subject}" designed for {grade}.
Provide the response in structured JSON format with keys: "title", "gradeLevel", "duration", "objectives" (array of strings), "materialsNeeded" (array of strings), "introduction" (string), "mainActivity" (string), "assessment" (string).
Return ONLY the JSON object, no markdown or additional text."""

        if not model:
            print("No Gemini API Key found. Returning mock lesson plan.")
            return AiService.get_mock_lesson_plan(subject, topic, grade)

        try:
            response = model.generate_content(prompt)
            text = response.text or ""
            clean_json = text.replace("```json", "").replace("```", "").strip()
            return json.loads(clean_json)
        except Exception as error:
            print("Gemini API Error in generate_lesson_plan:", error)
            return AiService.get_mock_lesson_plan(subject, topic, grade)

    @staticmethod
    async def generate_performance_insights(student_name: str, grades: list, attendance: int) -> str:
        model = AiService.get_gemini_model()
        grades_summary = ", ".join([f"{g.subject}: {g.score}/{g.maxScore}" for g in grades])
        prompt = f"""Analyze this student's records and generate a warm, encouraging, yet professional performance insight report card summary.
Student Name: {student_name}
Grades: {grades_summary}
Attendance: {attendance}%

Write 2 concise paragraphs:
1. Praise their strong areas and address where they need improvement based on grades and attendance.
2. Provide 3 specific, highly actionable study tips tailored to their marks."""

        if not model:
            print("No Gemini API Key found. Returning mock performance insights.")
            return f"""### Performance Insights for {student_name}
Overall, {student_name} has demonstrated a positive attitude toward learning. With a solid attendance record of {attendance}%, they are consistently exposed to the coursework. Their strongest subjects are reflected in their grades, though there are areas in subjects like Math where additional focused exercises would greatly improve their analytical skills and understanding.

**Actionable Study Tips:**
1. **Targeted Problem Solving**: Dedicate 20 minutes daily to practice algebra and coordinate geometry challenges.
2. **Interactive Group Studies**: Engage with peers to discuss and write down explanations of complex scientific concepts.
3. **Weekly Progress Reviews**: Use self-quizzing at the end of each week to measure retention before moving to new lessons."""

        try:
            response = model.generate_content(prompt)
            return response.text or "Insights could not be generated at this time."
        except Exception as error:
            print("Gemini API Error in generate_performance_insights:", error)
            return f"### Performance Insights for {student_name} (Fallback)\n{student_name} is making progress. With attendance at {attendance}%, consistency in class participation remains high. Focus on reinforcing core concepts where marks are lower, particularly by resolving practical questions and revising chapters systematically."

    @staticmethod
    def get_mock_quiz(subject: str, topic: str) -> list:
        return [
            {
                "question": f"Which of the following is a primary concept of {topic or subject}?",
                "options": ["Core Element A", "Substance Element B", "Unrelated Factor C", "None of the above"],
                "correctAnswer": "Core Element A",
                "explanation": f"Core Element A is fundamental to the study of {topic or subject} as defined in standard curricula."
            },
            {
                "question": f"How does {topic or subject} primarily impact its surrounding environment?",
                "options": ["By reducing energy consumption", "Through chemical stabilization", "Direct metabolic synthesis", "All of the above"],
                "correctAnswer": "All of the above",
                "explanation": "All listed processes are active and vital components."
            },
            {
                "question": f"In what year was a major discovery regarding {topic or subject} officially published?",
                "options": ["1859", "1912", "1953", "1991"],
                "correctAnswer": "1953",
                "explanation": "1953 marked the milestone publication of structured DNA modeling and corresponding chemical frameworks."
            },
            {
                "question": f"What is the most effective method to measure or evaluate {topic or subject}?",
                "options": ["Qualitative observation", "Spectrophotometric analysis", "Quantitative mass charting", "Standard calibration benchmarks"],
                "correctAnswer": "Standard calibration benchmarks",
                "explanation": "Standard benchmarks give a uniform reference scale that is highly repeatable."
            },
            {
                "question": f"Who is widely recognized for pioneering research on {topic or subject}?",
                "options": ["Dr. Evelyn Boyd Granville", "Dr. Rosalind Franklin", "Marie Curie", "Albert Einstein"],
                "correctAnswer": "Dr. Rosalind Franklin",
                "explanation": "Dr. Rosalind Franklin made critical structural insights that unlocked subsequent modern scientific discoveries."
            }
        ]

    @staticmethod
    def get_mock_lesson_plan(subject: str, topic: str, grade: str) -> dict:
        return {
            "title": f"Introduction to {topic or 'Core Subject'}",
            "gradeLevel": grade or "Middle School",
            "duration": "45 Minutes",
            "objectives": [
                f"Understand the core terminology of {topic}.",
                "Apply theoretical formulas/laws to solve simple equations.",
                "Participate in active group analysis of practical applications."
            ],
            "materialsNeeded": [
                "Interactive whiteboard slides",
                "Student worksheets and handouts",
                "Colored markers and chart papers"
            ],
            "introduction": f"Begin by asking the class: 'What comes to your mind when you think of {topic}?' Spend 5 minutes gathering keywords and forming an active concept map on the board to connect their previous knowledge.",
            "mainActivity": f"Divide students into groups of four. Distribute the review sheets. Have each group analyze one primary function of {topic} and prepare a 2-minute summary pitch. Circulate to check for misconceptions and guide individual group discussions.",
            "assessment": "Conclude the session with a 5-question multiple-choice checkout quiz to instantly measure student comprehension and identify topics that require revision."
        }
