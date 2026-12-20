# Beyond the P2 License

What a Microsoft Entra ID P2 licence actually protects, tested in my own lab tenant.

| Project | In one line |
| --- | --- |
| [1. Counting the real admins](Counting%20the%20real%20admins/) | 10 identities hold Global Administrator permanently, and 16 can become one by some route. |
| [2. Ranking the risky apps](Ranking%20the%20risky%20apps/) | 56 apps scored with 8 written rules. Four tie at the top, and 37 of 49 app registrations have no owner. |
| [3. Paths to Global Admin](Paths%20to%20Global%20Admin/) | 6 people and 1 app can reach Global Administrator without holding it, in 3 steps or fewer. |
| [4. The change nobody flagged](The%20change%20nobody%20flagged/) | An app got a new permission and a secret with no alert. Only the Global Administrator activation sent an email. |
| [5. What the agent did next](What%20the%20agent%20did%20next/) | An AI agent described a change it never made. Graph activity logs recorded every request, including a refused change the audit log never showed. |
| [6. Before and after hardening](Before%20and%20after%20hardening/) | Eight fixes using only P2 cut the paths to Global Administrator from 6 people and 1 app to the 2 accounts meant to be eligible, and both now need approval. |
