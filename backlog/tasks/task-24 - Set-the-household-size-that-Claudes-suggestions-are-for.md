---
id: TASK-24
title: Set the household size that Claude's suggestions are for
status: done
assignee: []
created_date: '2026-12-04 12:02'
labels:
  - quick
dependencies: []
type: feature
ordinal: 21000
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Suggested ingredient amounts were fixed at 4 servings. The household now has a size, set in Settings, that title suggestions use. Pasted recipes keep their own amounts.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Settings has a Household size stepper (1–12, default 4), shared by everyone in the household
- [x] #2 Title suggestions ask Claude for that many servings
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Household gets a servings attribute (1–12, default 4; migration) and set_servings. Settings shows a −/+ stepper after Language; the meal form passes the household's servings to Claude.suggest_ingredients/4.
<!-- SECTION:FINAL_SUMMARY:END -->
