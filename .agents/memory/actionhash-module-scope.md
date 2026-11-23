---
name: ActionHash scaffold scope
description: The user's boundary between the ActionHash base module and future production behavior.
---

Keep ActionHash as a base scaffold. Do not write or integrate its production module logic unless the user explicitly asks.

**Why:** The user asked for a mock/default module base and said they will write and connect the production code themselves.

**How to apply:** Make future ActionHash changes only within the requested scaffold until the user asks for production behavior.
