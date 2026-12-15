"""Audit one chapter in a local PocketBase export. Never contact a server or emit prose."""
import argparse
import json
import sys
from pathlib import Path


def require(ok, message):
    if not ok:
        raise ValueError(message)


def load_json(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def word(value):
    return isinstance(value, str) and bool(value.strip())


def records(folder, name):
    """Accept a complete response or an ordered array of complete response pages."""
    raw = load_json(folder / f"{name}.json")
    pages = raw if isinstance(raw, list) else [raw]
    require(pages, f"{name}: empty export")
    result = {}
    totals = None
    for number, page in enumerate(pages, 1):
        error = f"{name}: invalid or incomplete page {number}"
        require(isinstance(page, dict) and isinstance(page.get("items"), list), error)
        items = page["items"]
        fields = ("page", "perPage", "totalItems", "totalPages")
        if len(pages) != 1 or any(key in page for key in fields):
            require(all(type(page.get(key)) is int for key in fields), error)
            current, size, count, last = (page[key] for key in fields)
            require(size > 0 and count >= 0 and number == current, error)
            require(last == (count + size - 1) // size or (count == 0 and last == 1), error)
            require(len(pages) == max(last, 1) and len(items) == min(size, count - len(result)), error)
            require(totals is None or totals == (size, count), error)
            totals = size, count
        for row in items:
            require(isinstance(row, dict) and word(row.get("id")), f"{name}: missing ID")
            key = row["id"]
            require(key.strip() == key and key not in result, f"{name}: invalid or duplicate ID {key}")
            require(row.get("collectionName", name) == name, f"{name}: wrong collection")
            result[key] = row
    return result


def action(raw, where):
    require(isinstance(raw, dict), f"{where}: invalid choice")
    targets = raw.get("to", [])
    if isinstance(targets, str):
        targets = [targets]
    require(isinstance(targets, list) and all(isinstance(t, str) for t in targets), f"{where}: invalid to")
    timer = raw.get("time_limit")
    timer = 0 if timer is None else timer
    timeout = raw.get("timeout_to")
    timeout = "" if timeout is None else timeout
    require(type(timer) is int and 0 <= timer <= 2**32 - 1 and isinstance(timeout, str), f"{where}: invalid timer")
    require(raw.get("same_page") is None or type(raw["same_page"]) is bool, f"{where}: invalid same_page")
    return {
        "to": [t.strip() for t in targets if t.strip()],
        "time_limit": timer,
        "timeout_to": [t.strip() for t in timeout.split(",") if t.strip()],
        "same_page": raw.get("same_page") is True,
    }


def reachable(graph, start):
    seen, todo = set(), [start]
    while todo:
        key = todo.pop()
        if key in graph and key not in seen:
            seen.add(key)
            todo.extend(graph[key])
    return seen


def cycle_edges(graph):
    """Identify DFS back edges, including cycles in disconnected components."""
    seen, active, loops = set(), set(), []
    for root in sorted(graph):
        if root in seen:
            continue
        stack = [(root, iter(graph[root]))]
        active.add(root)
        seen.add(root)
        while stack:
            key, outgoing = stack[-1]
            edge = next(outgoing, None)
            if edge is None:
                active.remove(key)
                stack.pop()
                continue
            target = edge[-1]
            if target in active:
                loops.append(edge)
            elif target not in seen:
                seen.add(target)
                active.add(target)
                stack.append((target, iter(graph[target])))
    return loops


def audit(folder, start, locales=(), review=None):
    chapters = records(folder, "chapters")
    all_nodes = records(folder, "paragraphs")
    require(start in all_nodes, f"Missing start {start}")
    texts = {}
    for key, row in all_nodes.items():
        chapter = row.get("chapter_id")
        require(word(chapter) and chapter in chapters, f"{key}: unknown chapter")
        require(isinstance(row.get("choices"), list) and isinstance(row.get("texts"), list),
                f"{key}: expected choices and texts")
        texts[key] = {}
        seen_languages = set()
        for text in row["texts"]:
            require(isinstance(text, dict) and word(text.get("lang")), f"{key}: invalid language")
            lang = text["lang"]
            require(lang not in seen_languages, f"{key}: duplicate language {lang}")
            seen_languages.add(lang)
            require(isinstance(text.get("paragraphs"), str) and isinstance(text.get("choices"), list)
                    and all(isinstance(label, str) for label in text["choices"]), f"{key}: invalid translation")
            if text["paragraphs"].strip():
                texts[key][lang] = text["choices"]
    chapter = all_nodes[start]["chapter_id"]
    nodes = {key: [action(c, f"{key}[{i}]") for i, c in enumerate(row["choices"])]
             for key, row in sorted(all_nodes.items()) if row["chapter_id"] == chapter}
    languages = sorted(set(locales) or {t["lang"] for k in nodes for t in all_nodes[k]["texts"]})
    require(languages and all(map(word, languages)), "Missing story locale")

    # A review can classify a genuine stop, an empty option or one precise
    # return edge. It cannot turn an absent destination into a valid record.
    review = {} if review is None else review
    require(isinstance(review, dict) and set(review) <= {"endings", "locked", "loop_edges"}
            and all(isinstance(items, list) for items in review.values()), "Invalid review")
    stops = [key for key, actions in nodes.items() if not actions]
    empty, missing, inactive, external, edges = [], [], [], [], []
    for key, actions in nodes.items():
        for i, choice in enumerate(actions):
            if not choice["to"]:
                empty.append([key, i])
            for kind in ("to", "timeout_to"):
                for target in choice[kind]:
                    edge = [key, i, kind, target]
                    if target not in all_nodes:
                        missing.append(edge)
                    elif target not in nodes:
                        external.append(edge)
                    if kind == "timeout_to" and not choice["time_limit"]:
                        inactive.append(edge)
                    elif target in all_nodes:
                        edges.append(edge)

    def graph(timed, lang=None):
        result = {k: [] for k in nodes if lang is None or lang in texts[k]}
        for key, i, kind, target in edges:
            if key not in result or target not in result or (not timed and kind == "timeout_to"):
                continue
            if lang is not None:
                labels = texts[key][lang]
                if i >= len(labels) or not word(labels[i]):
                    continue
                # A timer runs only when its own normal choice can be selected.
                if kind == "timeout_to" and not any(lang in texts[t] for t in nodes[key][i]["to"] if t in texts):
                    continue
            result[key].append(target)
        return result

    full = graph(True)
    direct, timed = reachable(graph(False), start), reachable(full, start)
    internal = [e for e in edges if e[-1] in nodes]
    for item in review.get("endings", []):
        require(item in stops, "Review references a non-terminal or absent node")
    for item in review.get("locked", []):
        require(item in empty and type(item[1]) is int and not nodes[item[0]][item[1]]["timeout_to"],
                "Review references a non-empty or absent choice")
    loops = review.get("loop_edges", [])
    for item in loops:
        require(item in internal and type(item[1]) is int and item[0] in reachable(full, item[-1]),
                "Review references an absent or non-cyclic edge")
    unchecked = {k: [] for k in nodes}
    for edge in internal:
        if edge not in loops:
            unchecked[edge[0]].append(edge)

    issues = {
        "missing_targets": missing,
        "empty_choices": [entry for entry in empty if entry not in review.get("locked", [])],
        "unclassified_stops": [key for key in stops if key not in review.get("endings", [])],
        "unreachable": sorted(set(nodes) - timed),
        "review_cycles": cycle_edges(unchecked),
        "missing_text": [], "caption_count": [], "blank_captions": [], "translation_gaps": [],
    }
    coverage = {}
    for lang in languages:
        localized = graph(True, lang)
        visited = reachable(localized, start)
        coverage[lang] = {"translated": len(localized), "reachable": len(visited),
                          "translated_unreachable": sorted(set(localized) - visited)}
        for key, actions in nodes.items():
            if lang not in texts[key]:
                issues["missing_text"].append([key, lang])
                continue
            captions = texts[key][lang]
            if len(captions) != len(actions):
                issues["caption_count"].append([key, lang, len(actions), len(captions)])
            for i, label in enumerate(captions):
                if not word(label):
                    issues["blank_captions"].append([key, i, lang])
        for edge in edges:
            if lang in texts[edge[0]] and lang not in texts[edge[-1]]:
                issues["translation_gaps"].append(edge + [lang])

    outgoing = {edge[0] for edge in edges}
    return {
        "chapter": chapter, "start": start,
        "summary": {"nodes": len(nodes), "choices": sum(map(len, nodes.values())),
                    "direct": len(direct), "with_timers": len(timed),
                    "empty": len(empty), "no_choices": len(stops)},
        "via_timer": sorted(timed - direct), "inactive_timeouts": inactive,
        "no_visible_successor": [k for k, choices in nodes.items() if choices and k not in outgoing],
        "chapter_exits": external, "coverage": coverage, "issues": issues,
        "review": review, "nodes": nodes,
    }


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("folder", type=Path, help="directory containing chapters.json and paragraphs.json")
    cli.add_argument("--start", required=True, help="Start node ID in the external export")
    cli.add_argument("--locale", action="append", default=[], help="repeat for release locales, defaults to all observed")
    cli.add_argument("--review", type=Path, help="author-approved endings, locked choices and loop edges")
    args = cli.parse_args()
    try:
        review = load_json(args.review) if args.review else {}
        require(isinstance(review, dict), "Review must be an object")
        result = audit(args.folder, args.start, args.locale, review)
    except (ValueError, OSError) as exc:
        cli.error(str(exc))
    print(json.dumps(result, indent=2, ensure_ascii=False))
    return int(any(result["issues"].values()))


if __name__ == "__main__":
    sys.exit(main())
