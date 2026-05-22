import { GoogleGenAI } from '@google/gen-ai';

export class AiService {
  private static getGeminiClient(): GoogleGenAI | null {
    const apiKey = process.env.GEMINI_API_KEY;
    if (!apiKey || apiKey.startsWith('YOUR_') || apiKey === '') {
      return null;
    }
    try {
      return new GoogleGenAI({ apiKey });
    } catch (e) {
      console.warn("Failed to initialize GoogleGenAI client:", e);
      return null;
    }
  }

  /**
   * Generates a 5-question multiple choice quiz on a given topic/subject.
   */
  static async generateQuiz(subject: string, topic: string): Promise<any> {
    const client = this.getGeminiClient();
    
    const prompt = `You are a professional educational assistant. Create a high-quality 5-question multiple-choice quiz about "${topic}" in the subject of "${subject}".
Return ONLY a valid JSON array of question objects, with no markdown formatting, no code blocks, and no extra text.
The JSON structure must be exactly:
[
  {
    "question": "The question text here?",
    "options": ["Option A", "Option B", "Option C", "Option D"],
    "correctAnswer": "Option A",
    "explanation": "Brief explanation of why the answer is correct."
  }
]`;

    if (!client) {
      console.log("No Gemini API Key found or invalid key. Returning mock quiz fallback data.");
      return this.getMockQuiz(subject, topic);
    }

    try {
      const response = await client.models.generateContent({
        model: 'gemini-1.5-flash',
        contents: prompt,
      });

      const text = response.text || '';
      // Clean up markdown markers if Gemini returned them
      const cleanJson = text
        .replace(/```json/g, '')
        .replace(/```/g, '')
        .trim();

      return JSON.parse(cleanJson);
    } catch (error) {
      console.error("Gemini API Error in generateQuiz:", error);
      return this.getMockQuiz(subject, topic);
    }
  }

  /**
   * Generates a lesson plan for teachers.
   */
  static async generateLessonPlan(subject: string, topic: string, grade: string): Promise<any> {
    const client = this.getGeminiClient();
    const prompt = `Create a structured lesson plan for "${topic}" in "${subject}" designed for ${grade}.
Provide the response in structured JSON format with: "title", "gradeLevel", "duration", "objectives" (array), "materialsNeeded" (array), "introduction" (text), "mainActivity" (text), "assessment" (text).
Return ONLY the JSON object, no markdown or additional text.`;

    if (!client) {
      console.log("No Gemini API Key found. Returning mock lesson plan.");
      return this.getMockLessonPlan(subject, topic, grade);
    }

    try {
      const response = await client.models.generateContent({
        model: 'gemini-1.5-flash',
        contents: prompt,
      });

      const text = response.text || '';
      const cleanJson = text
        .replace(/```json/g, '')
        .replace(/```/g, '')
        .trim();

      return JSON.parse(cleanJson);
    } catch (error) {
      console.error("Gemini API Error in generateLessonPlan:", error);
      return this.getMockLessonPlan(subject, topic, grade);
    }
  }

  /**
   * Generates feedback and insights from a student's grades and attendance.
   */
  static async generatePerformanceInsights(studentName: string, grades: any[], attendance: number): Promise<string> {
    const client = this.getGeminiClient();
    const gradesSummary = grades.map(g => `${g.subject}: ${g.score}/${g.maxScore}`).join(', ');
    const prompt = `Analyze this student's records and generate a warm, encouraging, yet professional performance insight report card summary.
Student Name: ${studentName}
Grades: ${gradesSummary}
Attendance: ${attendance}%

Write 2 concise paragraphs:
1. Praise their strong areas and address where they need improvement based on grades and attendance.
2. Provide 3 specific, highly actionable study tips tailored to their marks.`;

    if (!client) {
      console.log("No Gemini API Key found. Returning mock performance insights.");
      return `### Performance Insights for ${studentName}
Overall, ${studentName} has demonstrated a positive attitude toward learning. With a solid attendance record of ${attendance}%, they are consistently exposed to the coursework. Their strongest subjects are reflected in their grades, though there are areas in subjects like Math where additional focused exercises would greatly improve their analytical skills and understanding.

**Actionable Study Tips:**
1. **Targeted Problem Solving**: Dedicate 20 minutes daily to practice algebra and coordinate geometry challenges.
2. **Interactive Group Studies**: Engage with peers to discuss and write down explanations of complex scientific concepts.
3. **Weekly Progress Reviews**: Use self-quizzing at the end of each week to measure retention before moving to new lessons.`;
    }

    try {
      const response = await client.models.generateContent({
        model: 'gemini-1.5-flash',
        contents: prompt,
      });

      return response.text || "Insights could not be generated at this time.";
    } catch (error) {
      console.error("Gemini API Error in generatePerformanceInsights:", error);
      return `### Performance Insights for ${studentName} (Fallback)
${studentName} is making progress. With attendance at ${attendance}%, consistency in class participation remains high. Focus on reinforcing core concepts where marks are lower, particularly by resolving practical questions and revising chapters systematically.`;
    }
  }

  // --- Fallback Mock Generators ---
  private static getMockQuiz(subject: string, topic: string) {
    return [
      {
        question: `Which of the following is a primary concept of ${topic || subject}?`,
        options: ["Core Element A", "Substance Element B", "Unrelated Factor C", "None of the above"],
        correctAnswer: "Core Element A",
        explanation: `Core Element A is fundamental to the study of ${topic || subject} as defined in standard curricula.`
      },
      {
        question: `How does ${topic || subject} primarily impact its surrounding environment?`,
        options: ["By reducing energy consumption", "Through chemical stabilization", "Direct metabolic synthesis", "All of the above"],
        correctAnswer: "All of the above",
        explanation: "All listed processes are active and vital components."
      },
      {
        question: `In what year was a major discovery regarding ${topic || subject} officially published?`,
        options: ["1859", "1912", "1953", "1991"],
        correctAnswer: "1953",
        explanation: "1953 marked the milestone publication of structured DNA modeling and corresponding chemical frameworks."
      },
      {
        question: `What is the most effective method to measure or evaluate ${topic || subject}?`,
        options: ["Qualitative observation", "Spectrophotometric analysis", "Quantitative mass charting", "Standard calibration benchmarks"],
        correctAnswer: "Standard calibration benchmarks",
        explanation: "Standard benchmarks give a uniform reference scale that is highly repeatable."
      },
      {
        question: `Who is widely recognized for pioneering research on ${topic || subject}?`,
        options: ["Dr. Evelyn Boyd Granville", "Dr. Rosalind Franklin", "Marie Curie", "Albert Einstein"],
        correctAnswer: "Dr. Rosalind Franklin",
        explanation: "Dr. Rosalind Franklin made critical structural insights that unlocked subsequent modern scientific discoveries."
      }
    ];
  }

  private static getMockLessonPlan(subject: string, topic: string, grade: string) {
    return {
      title: `Introduction to ${topic || 'Core Subject'}`,
      gradeLevel: grade || 'Middle School',
      duration: '45 Minutes',
      objectives: [
        `Understand the core terminology of ${topic}.`,
        `Apply theoretical formulas/laws to solve simple equations.`,
        `Participate in active group analysis of practical applications.`
      ],
      materialsNeeded: [
        'Interactive whiteboard slides',
        'Student worksheets and handouts',
        'Colored markers and chart papers'
      ],
      introduction: `Begin by asking the class: 'What comes to your mind when you think of ${topic}?' Spend 5 minutes gathering keywords and forming an active concept map on the board to connect their previous knowledge.`,
      mainActivity: `Divide students into groups of four. Distribute the review sheets. Have each group analyze one primary function of ${topic} and prepare a 2-minute summary pitch. Circulate to check for misconceptions and guide individual group discussions.`,
      assessment: `Conclude the session with a 5-question multiple-choice checkout quiz to instantly measure student comprehension and identify topics that require revision.`
    };
  }
}
