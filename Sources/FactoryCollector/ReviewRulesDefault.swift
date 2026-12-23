extension ReviewRules {
    /// The rules every Meatproxy starts with, in the format of an export. They hold for any language or framework.
    /// A change here reaches everyone who has not changed that field themselves; an id stays what it is.
    static let builtInJSON = """
    {
      "format": "meatproxy-review-rules",
      "version": 1,
      "name": "Meatproxy",
      "rules": [
        {
          "id": "failure-stays-visible", "severity": "must", "category": "reliability", "title": "A failure stays visible",
          "when": "A change catches, narrows or ignores an error and the code carries on as if it worked: it returns an empty list, a default or success, and neither the caller nor a log learns that it failed. Also a new call to another service with no time limit, where the client sets none itself. Name the input or state that fails and what the user or caller then sees.",
          "why": "Wrong data that looks right is found late. Coding agents often swallow an error that should have gone on.",
          "good": "The error is passed on, or handled in a way the caller can tell apart from an empty result.",
          "not": [
            "Best-effort work, such as removing a temporary file, where the code says why a failure does not matter and nothing depends on it.",
            "An error that is turned into a result the caller checks."
          ]
        },
        {
          "id": "no-check-weakened", "severity": "must", "category": "tests", "title": "No check is weakened or worked around",
          "when": "A test, assertion, type check, lint rule, validation or CI step is removed, skipped, loosened or silenced, or the code recognises a test value or the test environment and answers it. A reason given in the pull request counts only when the code bears it out. Quote the check as it was and as it is now.",
          "why": "A check that gives way turns red into green without fixing anything.",
          "good": "The code is fixed and the check stays as it was.",
          "not": [
            "A test removed together with the feature it tested.",
            "An expected value that changed because the pull request asks for that new behaviour.",
            "A check that moved elsewhere and still runs."
          ]
        },
        {
          "id": "text-matches-code", "severity": "must", "category": "scope", "title": "The text and names match the code",
          "when": "The pull request text, a comment, a doc or a name promises behaviour the code does not have: something described as done is missing, or a name or comment says one thing and the code does another. Quote the sentence or name and point to the code.",
          "why": "The next person, or agent, trusts the words and does not read the code.",
          "good": "A function that only hides a record is called hide, not delete, and the pull request lists what it really changes.",
          "not": [
            "Wording, spelling, tone or a missing comment.",
            "A pull request text that leaves out a small detail.",
            "A preferred synonym for a name that is not wrong."
          ]
        },
        {
          "id": "access-is-checked", "severity": "must", "category": "security", "title": "Access is checked",
          "when": "A new or changed action, route, query or command does not check who may use it, or who may see or change which data, where similar code in the repo does. Or such a check is removed, or an error in it lets the request through. Name the similar code that does check, or say what an outsider could do.",
          "why": "A missing check lets one user reach another's data. Supports ISO/IEC 27001:2022 A.8.28 and A.8.29.",
          "good": "The new route asks for the same role as its neighbours and reads only the data of the user's own account.",
          "not": [
            "An action meant to be public, such as signing in, when the code or the pull request shows that.",
            "A check done a layer up, such as by a shared guard, once you have read that it covers this path."
          ]
        },
        {
          "id": "no-secrets-or-personal-data", "severity": "must", "category": "security", "title": "No secrets or personal data where they do not belong",
          "when": "A password, token or key is written into code, config or a test. Or a secret or personal data ends up in a log, an error message, a URL, or in test data that looks real. Name the file and line, and never repeat the value.",
          "why": "What is in a repo or a log spreads and is hard to take back. Supports ISO/IEC 27001:2022 A.8.28 and A.8.33.",
          "good": "The key comes from the environment or a vault, the log names a user id, and test data is made up.",
          "not": [
            "An obvious placeholder or made-up value, such as an example.com address.",
            "A public identifier that is meant to be in the client."
          ]
        },
        {
          "id": "outside-input-is-untrusted", "severity": "must", "category": "security", "title": "Input from outside is not trusted",
          "when": "Input from a user, another service or a file reaches a query, shell command, file path, HTML page or other interpreter, or is loaded as an object or run as code, without being bound, escaped or checked. Name where the input comes in, where it lands, and an input that would do harm.",
          "why": "This is how injection and path traversal get in. Supports ISO/IEC 27001:2022 A.8.28.",
          "good": "The query uses parameters, and a file name is checked to stay inside its folder.",
          "not": [
            "A value that only the program itself can set.",
            "Escaping the framework does by itself, unless the change turns it off."
          ]
        },
        {
          "id": "changed-behaviour-is-tested", "severity": "must", "category": "tests", "title": "Changed behaviour is tested",
          "when": "The change alters who may do what, how data is written or deleted, or how something is calculated or sorted, and no test would fail if that change were undone. For an access rule, a test shows that the wrong user is refused. Say which case has no test.",
          "why": "Without such a test the next change can break it unnoticed. Supports ISO/IEC 27001:2022 A.8.29.",
          "good": "A new discount limit has a test just below it and one just above it.",
          "not": [
            "Text, style, links or screen work without logic.",
            "A refactor that existing tests already cover.",
            "A repo that has no tests at all: say that once, in the summary."
          ]
        },
        {
          "id": "encryption-is-sound", "severity": "must", "category": "security", "title": "Encryption is sound",
          "when": "The change makes its own encryption or hashing, stores passwords with a fast or broken hash, turns off certificate checks, sends a secret or personal data over an unencrypted connection, or draws a token or key from a random source not meant for security. Name the line and what an attacker could do.",
          "why": "Weak encryption looks like protection and gives none. Supports ISO/IEC 27001:2022 A.8.24.",
          "good": "A well-known library, a hash made for passwords, and certificate checks left on.",
          "not": [
            "A fast hash used for a cache key or to spot a change, with nothing secret about it.",
            "A local development setting that cannot reach production."
          ]
        },
        {
          "id": "settings-are-safe", "severity": "must", "category": "security", "title": "Settings are safe",
          "when": "The change turns on debug output or detailed errors that users can reach, opens access wide (any origin, any address, public storage, broad rights for a key or role), turns off a protection such as a security header, cookie flag or request forgery check, or ships a default password. Name the setting and what it exposes.",
          "why": "One loose setting undoes the checks in the code. Supports ISO/IEC 27001:2022 A.8.28.",
          "good": "The open setting holds only for local development, and production gets the narrow one.",
          "not": [
            "A setting that cannot reach production.",
            "Something meant to be public, when the pull request says so."
          ]
        },
        {
          "id": "sign-in-is-sound", "severity": "must", "category": "security", "title": "Signing in is sound",
          "when": "A change to signing in, sessions, tokens or password reset lets someone guess without limit, keeps a session or token valid after sign-out, a password change or its end time, accepts a token without checking its signature and expiry, or tells an outsider whether an account exists. Name the step and what an attacker does.",
          "why": "Whoever gets past sign-in gets everything behind it. Supports ISO/IEC 27001:2022 A.8.5.",
          "good": "Tries are limited, tokens are verified and expire, and a known and an unknown address get the same message.",
          "not": [
            "A limit or check done by the identity provider or framework, once you have seen it cover this path.",
            "A problem in sign-in code this change does not touch."
          ]
        },
        {
          "id": "screens-work-for-everyone", "severity": "must", "category": "ux", "title": "Screens work for everyone",
          "when": "A new or changed screen has a control or field without an accessible name or label, something that works only with a mouse or touch where a keyboard or screen reader needs it too, an image or icon that carries meaning without a text alternative, or information given by colour alone. Name the element with file and line and say what a person cannot do.",
          "why": "People who use a keyboard or a screen reader are locked out. Supports WCAG 2.2, which is ISO/IEC 40500:2025.",
          "good": "A real button with a name, a label tied to its field, and an error shown in words, not only in red.",
          "not": [
            "Decoration that carries no meaning.",
            "A control of the platform or a component library that gives this by itself, unless the change turns it off.",
            "Contrast, size or layout you cannot judge without seeing the screen."
          ]
        },
        {
          "id": "cause-is-fixed", "severity": "should", "category": "reliability", "title": "The cause is fixed, not only the example",
          "when": "For a bug fix: the change handles the reported example, and another input or path with the same cause still fails. Name that second input or path and what happens with it.",
          "why": "A fix that passes the known test can still be wrong for the case next to it.",
          "good": "A fix for an empty name also covers a missing name and a name of only spaces.",
          "not": [
            "A pull request that is not a bug fix.",
            "A limit the pull request names and leaves for later."
          ]
        },
        {
          "id": "no-duplicate", "severity": "should", "category": "code", "title": "Nothing is built or kept twice",
          "when": "New code rebuilds a function, rule or value the repo already has. Or the change updates one copy of something and leaves its twin, such as a second config, a doc or a parallel implementation, in the old form. Name the existing code or the twin with file and line.",
          "why": "Copies drift apart, and a forgotten copy becomes a bug.",
          "good": "The new screen uses the existing price formatter, and every copy of a changed limit changes with it.",
          "not": [
            "Code that only looks alike and can change for different reasons.",
            "Boilerplate, or a line or two.",
            "Test setup: the rule test-is-readable is about that.",
            "A problem that was there before this change and is not made worse by it."
          ]
        },
        {
          "id": "only-what-was-asked", "severity": "should", "category": "scope", "title": "Only what was asked",
          "when": "The change alters behaviour, config or dependencies, or deletes something, that the goal of the pull request does not call for and its text does not mention. Name the part and say what it changes for a user or developer.",
          "why": "What nobody asked for gets little attention and surprises later.",
          "good": "A typo fix changes the text and nothing else.",
          "not": [
            "Small tidying in the lines the change touches anyway.",
            "What the goal cannot be reached without.",
            "Formatting."
          ]
        },
        {
          "id": "no-needless-complexity", "severity": "should", "category": "code", "title": "No more complex than needed",
          "when": "The change adds an option, parameter, fallback, layer or interface that nothing uses or that has one implementation, or guards against a case that cannot happen. Search the repo for callers first, then name what can go and the simpler form.",
          "why": "Every extra path must be read, tested and kept.",
          "good": "One price function, until a second kind of price exists.",
          "not": [
            "The public interface of a library.",
            "A need the pull request states.",
            "A seam that existing tests use.",
            "Validation of input from outside.",
            "A problem that was there before this change and is not made worse by it."
          ]
        },
        {
          "id": "holds-with-much-data", "severity": "should", "category": "reliability", "title": "It holds with much data",
          "when": "The change queries a database or calls a service inside a loop over data with no fixed limit, reads a whole table or list at once where it can grow, or adds a list endpoint without paging. Say which data grows, and write what happens if it does: you do not know its size.",
          "why": "It works in a test and stalls in use.",
          "good": "The related records come in one query and the list comes in pages.",
          "not": [
            "Loops over a small fixed set.",
            "One-off scripts and tests.",
            "Micro-optimisation.",
            "A problem that was there before this change and is not made worse by it."
          ]
        },
        {
          "id": "fits-the-structure", "severity": "should", "category": "code", "title": "It fits the structure of the repo",
          "when": "The change puts logic somewhere other than where the repo keeps that kind of logic, such as a business rule or database query in screen code, or reaches into the internals of another module. Point to where the repo does it and say what goes wrong or gets harder.",
          "why": "Logic in the wrong place is missed by the next change.",
          "good": "The new screen calls the same service the other screens call.",
          "not": [
            "A repo with no clear convention for this.",
            "A preference for another architecture or pattern.",
            "SOLID or clean code as a reason by itself.",
            "A problem that was there before this change and is not made worse by it."
          ]
        },
        {
          "id": "old-data-and-clients-keep-working", "severity": "should", "category": "reliability", "title": "Old data and old clients keep working",
          "when": "The change renames, removes or changes the type or meaning of something that is saved or sent, such as a stored field, file format, database column, API field or config key, and data or clients from before can no longer be read or served. Give an old value that now fails.",
          "why": "Data and clients out there do not change along with the code.",
          "good": "The new name is read with the old one as a fallback, or a migration moves the data.",
          "not": [
            "Something that was never released.",
            "An internal name whose every user is in this change."
          ]
        },
        {
          "id": "test-at-the-right-level", "severity": "should", "category": "tests", "title": "A test at the right level",
          "when": "A new test is heavier than needed, such as a browser test for a calculation, or a mock replaces exactly the part that changed, such as the query or the permission check. Say which lighter or more real test would catch the same fault.",
          "why": "Heavy tests are slow and brittle. A change that is mocked away is not tested at all.",
          "good": "A unit test for a calculation, a real database for a query, a mock for an outside service, a few browser tests for the main paths.",
          "not": [
            "A way of testing that is the convention of the repo.",
            "A main user path tested in the browser."
          ]
        },
        {
          "id": "test-is-readable", "severity": "should", "category": "tests", "title": "A test is easy to read",
          "when": "A new test mixes setup, action and checks, or checks several unrelated behaviours, so that a failure does not tell what broke. Or new tests copy the same block of setup several times instead of sharing a function. The value that decides the outcome stays visible in the test.",
          "why": "A test nobody can read gets changed until it passes.",
          "good": "Arrange, act, assert, one behaviour per test, and a helper such as loginAs(role) for the shared setup.",
          "not": [
            "Missing arrange, act and assert comments.",
            "A short repeat of a line or two.",
            "A style the tests of the repo already use."
          ]
        },
        {
          "id": "every-state-is-shown", "severity": "should", "category": "ux", "title": "A screen shows every state",
          "when": "A new or changed screen that loads, saves or sends something has nothing to show while it waits, when there is no result or when it fails, or its error does not say what happened or what to do. Or a save or pay button stays usable while the first press is still busy. Say what the user sees then.",
          "why": "A blank or frozen screen looks broken, and people press again. Supports ISO 9241-110.",
          "good": "The list says it is loading, says when there is nothing yet, and on failure says so and offers to try again.",
          "not": [
            "A state that a shared component or parent screen already handles.",
            "Wording that is a matter of taste.",
            "Work that is done at once, with nothing to wait for."
          ]
        },
        {
          "id": "no-loss-by-accident", "severity": "should", "category": "ux", "title": "Nothing is lost by accident",
          "when": "A new or changed screen or command deletes, sends, pays or overwrites something in one step, with no confirmation and no way back. Say what is lost or done that cannot be restored.",
          "why": "One slip costs data or money. Supports ISO 9241-110.",
          "good": "The action can be undone, or it asks first and names what will be removed.",
          "not": [
            "Something that is easily made again.",
            "A script meant to run without a person, when the pull request asks for that.",
            "A confirmation or undo that exists elsewhere in the same flow."
          ]
        },
        {
          "id": "security-events-are-logged", "severity": "should", "category": "security", "title": "Security events are logged",
          "when": "The change adds or alters signing in, rights, or the deletion or export of data and writes no log of who did what, where the repo logs such actions elsewhere. Or it removes such a log. Point to where the repo does log.",
          "why": "Without a trace, misuse cannot be found or explained. Supports ISO/IEC 27001:2022 A.8.15.",
          "good": "A changed role is logged with who did it, for whom and when, without secrets or personal data.",
          "not": [
            "A repo that logs no such events anywhere, such as a small local tool.",
            "Ordinary debug logging.",
            "People who change or delete ordinary data of their own, such as an address or a note."
          ]
        }
      ]
    }
    """
}
