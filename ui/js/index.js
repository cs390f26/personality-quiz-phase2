const activityNote = document.querySelector(".history-note");
const attemptHistoryMessage = document.querySelector(".attempt-history-message");
const attemptHistoryList = document.querySelector(".attempt-history-list");

async function getJson(url) {
    const response = await fetch(API_BASE + url);
    let data;
    try {
        data = await response.json();
    } catch {
        throw new Error(`The server returned an invalid response (${response.status}).`);
    }

    if (!response.ok) {
        throw new Error(data?.error?.message || `Request failed (${response.status}).`);
    }
    return data;
}

function renderAttempts(data) {
    if (!data || !Array.isArray(data.results)) {
        throw new Error("The server returned invalid quiz attempt history.");
    }

    if (data.results.length === 0) {
        attemptHistoryMessage.textContent = "No completed quiz attempts yet.";
        return;
    }

    const items = document.createDocumentFragment();
    for (const result of data.results) {
        if (
            !Number.isInteger(result.resultId) ||
            result.resultId < 1 ||
            typeof result.personName !== "string" ||
            typeof result.completedDate !== "string" ||
            !Array.isArray(result.personalities) ||
            result.personalities.some((personality) =>
                typeof personality !== "string"
            )
        ) {
            throw new Error("The server returned invalid quiz attempt history.");
        }

        const item = document.createElement("li");
        item.className = "attempt-history-item";
        const details = document.createElement("span");
        details.className = "attempt-history-details";
        details.textContent =
            `${result.personName} — ${result.personalities.join(" / ")} · ${result.completedDate}`;
        const link = document.createElement("a");
        link.className = "attempt-result-link";
        link.href = `results.html?resultId=${encodeURIComponent(result.resultId)}`;
        link.textContent = "View Results";
        item.append(details, link);
        items.append(item);
    }

    attemptHistoryList.replaceChildren(items);
    attemptHistoryMessage.hidden = true;
}

getJson("/statistics")
    .then((data) => {
        if (!Number.isInteger(data.totalCompleted) || data.totalCompleted < 0) {
            throw new Error("The server returned invalid quiz statistics.");
        }
        const attempts = data.totalCompleted;
        activityNote.textContent = `${attempts} quiz ${attempts === 1 ? "attempt" : "attempts"} completed. Individual recent results are not available yet.`;
    })
    .catch((error) => {
        activityNote.textContent = error instanceof Error
            ? `Quiz activity could not be loaded: ${error.message}`
            : "Quiz activity could not be loaded. Please try again later.";
    });

getJson("/quiz-results")
    .then(renderAttempts)
    .catch((error) => {
        attemptHistoryMessage.textContent = error instanceof Error
            ? `Past attempts could not be loaded: ${error.message}`
            : "Past attempts could not be loaded.";
    });
