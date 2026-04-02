#!/usr/bin/env bash
# =============================================================================
# gitdash - A beautiful terminal Git dashboard
# https://github.com/eatsleepcode-repeat/gitdash
# =============================================================================

set -euo pipefail

GITDASH_VERSION="1.0.0"

# =============================================================================
# COLOR DEFINITIONS
# =============================================================================
CYAN='\033[1;36m'
GREEN='\033[1;32m'
YELLOW='\033[1;33m'
MAGENTA='\033[1;35m'
RED='\033[1;31m'
BLUE='\033[1;34m'
WHITE='\033[1;37m'
RESET='\033[0m'
BOLD='\033[1m'
DIM='\033[2m'

# =============================================================================
# PLATFORM DETECTION
# =============================================================================
detect_os() {
    case "$(uname -s)" in
        Linux*)  echo "linux" ;;
        Darwin*) echo "mac" ;;
        CYGWIN*|MINGW*|MSYS*) echo "windows" ;;
        *) echo "unknown" ;;
    esac
}

OS=$(detect_os)

# Cross-platform date arithmetic
date_days_ago() {
    local days=$1
    if [ "$OS" = "mac" ]; then
        date -v-${days}d +%Y-%m-%d 2>/dev/null
    else
        date -d "$days days ago" +%Y-%m-%d 2>/dev/null
    fi
}

# Cross-platform open browser
open_url() {
    local url=$1
    if [ "$OS" = "mac" ]; then
        open "$url" 2>/dev/null || true
    elif [ "$OS" = "linux" ]; then
        xdg-open "$url" 2>/dev/null || true
    elif [ "$OS" = "windows" ]; then
        start "$url" 2>/dev/null || true
    fi
}

# =============================================================================
# UTILITY FUNCTIONS
# =============================================================================

# Check if we're in a git repo
require_git_repo() {
    if ! git rev-parse --git-dir > /dev/null 2>&1; then
        echo -e "${RED}❌ Not a git repository!${RESET}"
        exit 1
    fi
}

# Print a section header box
print_header() {
    local title="$1"
    local color="${2:-$CYAN}"
    echo -e "${color}╔══════════════════════════════════════════════════════════════╗${RESET}"
    printf "${color}║${RESET}%*s${color}║${RESET}\n" $(( (64 + ${#title}) / 2 )) "$title"
    echo -e "${color}╚══════════════════════════════════════════════════════════════╝${RESET}"
}

# Print a section box
print_box_top() {
    local title="$1"
    local color="${2:-$CYAN}"
    echo -e "${color}┏━━━━━━━━━━━━━━━━━━━━ ${title} ━━━━━━━━━━━━━━━━━━━━┓${RESET}"
}

print_box_bottom() {
    local color="${1:-$CYAN}"
    echo -e "${color}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}"
}

# Press enter to continue
press_enter() {
    echo -e "\n${CYAN}${BOLD}Press Enter to return to dashboard...${RESET}"
    read -r
}

# =============================================================================
# DATA COLLECTION
# =============================================================================
collect_git_info() {
    BRANCH=$(git branch --show-current 2>/dev/null || echo "detached")
    REPO_NAME=$(basename "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null || echo "unknown")
    REMOTE=$(git remote get-url origin 2>/dev/null || echo "No remote")
    TOTAL_COMMITS=$(git rev-list --count HEAD 2>/dev/null || echo "0")
    LAST_COMMIT=$(git log -1 --pretty=format:"%h - %s" 2>/dev/null || echo "No commits")
    AUTHOR=$(git log -1 --pretty=format:"%an" 2>/dev/null || echo "Unknown")
    COMMIT_DATE=$(git log -1 --pretty=format:"%ar" 2>/dev/null || echo "Unknown")
    STAGED=$(git diff --cached --numstat 2>/dev/null | wc -l | tr -d ' ')
    MODIFIED=$(git diff --numstat 2>/dev/null | wc -l | tr -d ' ')
    UNTRACKED=$(git ls-files --others --exclude-standard 2>/dev/null | wc -l | tr -d ' ')
    TOTAL_CHANGES=$((STAGED + MODIFIED + UNTRACKED))
    CONTRIBUTORS=$(git shortlog -sn --all 2>/dev/null | wc -l | tr -d ' ')
    FIRST_COMMIT=$(git log --reverse --pretty=format:"%ar" 2>/dev/null | head -1 || echo "Unknown")
    CODE_FILES=$(git ls-files 2>/dev/null | grep -cE '\.(js|jsx|ts|tsx|py|java|c|cpp|go|rs|rb|php|cs|swift|kt|scala|sh|bash|zsh|html|css|scss|sass|less|sql|r|m|h|hpp|vue|svelte)$' 2>/dev/null || echo "0")
    TODAY_COMMITS=$(git log --since="midnight" --oneline 2>/dev/null | wc -l | tr -d ' ')
    WEEK_COMMITS=$(git log --since="1 week ago" --oneline 2>/dev/null | wc -l | tr -d ' ')
}

collect_streak() {
    STREAK=0
    local check_date
    check_date=$(date +%Y-%m-%d)

    for i in $(seq 0 364); do
        check_date=$(date_days_ago "$i")
        if [ -z "$check_date" ]; then break; fi
        local day_commits
        day_commits=$(git log --since="$check_date 00:00" --until="$check_date 23:59" --oneline 2>/dev/null | wc -l | tr -d ' ')
        if [ "$day_commits" -gt 0 ]; then
            STREAK=$((STREAK + 1))
        else
            break
        fi
    done
}

collect_graph() {
    GRAPH=""
    for i in 6 5 4 3 2 1 0; do
        local day_date
        day_date=$(date_days_ago "$i")
        if [ -z "$day_date" ]; then
            GRAPH="${GRAPH}░"
            continue
        fi
        local day_commits
        day_commits=$(git log --since="$day_date 00:00" --until="$day_date 23:59" --oneline 2>/dev/null | wc -l | tr -d ' ')
        if [ "$day_commits" -eq 0 ]; then
            GRAPH="${GRAPH}░"
        elif [ "$day_commits" -le 2 ]; then
            GRAPH="${GRAPH}▒"
        elif [ "$day_commits" -le 5 ]; then
            GRAPH="${GRAPH}▓"
        else
            GRAPH="${GRAPH}█"
        fi
    done
}

collect_achievements() {
    ACHIEVEMENTS=()
    [ "$TOTAL_COMMITS" -ge 10 ]   && ACHIEVEMENTS+=("🥉 10+ Commits")
    [ "$TOTAL_COMMITS" -ge 50 ]   && ACHIEVEMENTS+=("🥈 50+ Commits")
    [ "$TOTAL_COMMITS" -ge 100 ]  && ACHIEVEMENTS+=("🥇 100+ Commits")
    [ "$TOTAL_COMMITS" -ge 500 ]  && ACHIEVEMENTS+=("💎 500+ Commits")
    [ "$TOTAL_COMMITS" -ge 1000 ] && ACHIEVEMENTS+=("👑 1000+ Commits")
    [ "$STREAK" -ge 3 ]           && ACHIEVEMENTS+=("🔥 3-Day Streak")
    [ "$STREAK" -ge 7 ]           && ACHIEVEMENTS+=("⚡ Week Warrior")
    [ "$STREAK" -ge 30 ]          && ACHIEVEMENTS+=("🌟 Monthly Master")
    [ "$CONTRIBUTORS" -ge 5 ]     && ACHIEVEMENTS+=("👥 Team Player")
    [ "$CONTRIBUTORS" -ge 10 ]    && ACHIEVEMENTS+=("🎪 Big Team")
}

# =============================================================================
# DASHBOARD RENDER
# =============================================================================
render_dashboard() {
    clear

    # Header
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${CYAN}║${RESET}                 ${BOLD}${WHITE}🚀 GIT DASHBOARD v${GITDASH_VERSION} 🚀${RESET}                  ${CYAN}║${RESET}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════════╝${RESET}\n"

    # Repository Info
    echo -e "${MAGENTA}┏━━━━━━━━━━━━━━━━━━━━ 📦 REPOSITORY INFO ━━━━━━━━━━━━━━━━━━━━┓${RESET}"
    echo -e "${WHITE}  📁 Name:${RESET}         ${GREEN}${REPO_NAME}${RESET}"
    echo -e "${WHITE}  🌿 Branch:${RESET}       ${MAGENTA}${BRANCH}${RESET}"
    echo -e "${WHITE}  🔗 Remote:${RESET}       ${BLUE}${REMOTE}${RESET}"
    echo -e "${WHITE}  📊 Commits:${RESET}      ${YELLOW}${TOTAL_COMMITS}${RESET}"
    echo -e "${WHITE}  👥 Contributors:${RESET} ${CYAN}${CONTRIBUTORS}${RESET}"
    echo -e "${WHITE}  📅 Repo Age:${RESET}     ${DIM}${FIRST_COMMIT}${RESET}"
    echo -e "${WHITE}  💻 Code Files:${RESET}   ${YELLOW}${CODE_FILES}${RESET}"
    echo -e "${MAGENTA}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"

    # Achievements
    if [ ${#ACHIEVEMENTS[@]} -gt 0 ]; then
        echo -e "${YELLOW}┏━━━━━━━━━━━━━━━━━━━━━ 🏅 ACHIEVEMENTS ━━━━━━━━━━━━━━━━━━━━━━┓${RESET}"
        for achievement in "${ACHIEVEMENTS[@]}"; do
            echo -e "${WHITE}  ${achievement}${RESET}"
        done
        echo -e "${YELLOW}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"
    fi

    # Commit Activity
    echo -e "${RED}┏━━━━━━━━━━━━━━━━━━━ 🔥 COMMIT ACTIVITY ━━━━━━━━━━━━━━━━━━━━┓${RESET}"
    echo -e "${WHITE}  🔥 Current Streak:${RESET} ${YELLOW}${STREAK} days${RESET}"
    echo -e "${WHITE}  📊 Last 7 Days:${RESET}   ${CYAN}${GRAPH}${RESET} ${DIM}(░=0 ▒=1-2 ▓=3-5 █=6+)${RESET}"
    echo -e "${RED}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"

    # Latest Commit
    echo -e "${YELLOW}┏━━━━━━━━━━━━━━━━━━━━━ 📝 LATEST COMMIT ━━━━━━━━━━━━━━━━━━━━━┓${RESET}"
    echo -e "${WHITE}  ${LAST_COMMIT}${RESET}"
    echo -e "${DIM}  👤 ${AUTHOR} • 🕐 ${COMMIT_DATE}${RESET}"
    echo -e "${YELLOW}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"

    # Working Directory
    echo -e "${CYAN}┏━━━━━━━━━━━━━━━━━━ 📊 WORKING DIRECTORY ━━━━━━━━━━━━━━━━━━━┓${RESET}"
    if [ "$TOTAL_CHANGES" -eq 0 ]; then
        echo -e "${GREEN}  ✨ Working tree clean - nothing to commit ✨${RESET}"
    else
        if [ "$STAGED" -gt 0 ]; then
            local staged_bar
            staged_bar=$(printf '█%.0s' $(seq 1 $((STAGED > 20 ? 20 : STAGED))))
            echo -e "${GREEN}  ✓ Staged:    ${staged_bar}${RESET} ${WHITE}${STAGED} files${RESET}"
        fi
        if [ "$MODIFIED" -gt 0 ]; then
            local modified_bar
            modified_bar=$(printf '█%.0s' $(seq 1 $((MODIFIED > 20 ? 20 : MODIFIED))))
            echo -e "${YELLOW}  ⚠ Modified:  ${modified_bar}${RESET} ${WHITE}${MODIFIED} files${RESET}"
        fi
        if [ "$UNTRACKED" -gt 0 ]; then
            local untracked_bar
            untracked_bar=$(printf '█%.0s' $(seq 1 $((UNTRACKED > 20 ? 20 : UNTRACKED))))
            echo -e "${RED}  ● Untracked: ${untracked_bar}${RESET} ${WHITE}${UNTRACKED} files${RESET}"
        fi
    fi
    echo -e "${CYAN}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"

    # Top Contributors
    echo -e "${BLUE}┏━━━━━━━━━━━━━━━━━━ 🏆 TOP CONTRIBUTORS ━━━━━━━━━━━━━━━━━━━━┓${RESET}"
    git --no-pager shortlog -sn --all 2>/dev/null | head -5 | while read -r commits contributor; do
        echo -e "  ${YELLOW}${commits} commits${RESET} ${WHITE}${contributor}${RESET}"
    done
    echo -e "${BLUE}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"

    # Recent Commits
    echo -e "${GREEN}┏━━━━━━━━━━━━━━━━━ 📜 RECENT COMMITS (5) ━━━━━━━━━━━━━━━━━━━┓${RESET}"
    git --no-pager log -5 --pretty=format:"%C(yellow)  %h%C(reset) %C(white)%s%C(reset) %C(blue)(%ar)%C(reset)" 2>/dev/null && echo "" || echo "  No commits yet"
    echo -e "${GREEN}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"

    # Quick Stats
    echo -e "${MAGENTA}┏━━━━━━━━━━━━━━━━━━━━━ ⚡ QUICK STATS ━━━━━━━━━━━━━━━━━━━━━━┓${RESET}"
    echo -e "${WHITE}  📅 Today:${RESET}     ${YELLOW}${TODAY_COMMITS} commits${RESET}"
    echo -e "${WHITE}  📆 This Week:${RESET} ${YELLOW}${WEEK_COMMITS} commits${RESET}"
    echo -e "${MAGENTA}┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛${RESET}\n"

    # Actions Menu
    echo -e "${CYAN}╔══════════════════════════════════════════════════════════════╗${RESET}"
    echo -e "${CYAN}║${RESET}                      ${BOLD}${WHITE}⚡ QUICK ACTIONS ⚡${RESET}                      ${CYAN}║${RESET}"
    echo -e "${CYAN}╚══════════════════════════════════════════════════════════════╝${RESET}\n"
    echo -e "${WHITE}  ${BOLD}1${RESET})  📝 Show detailed status       ${WHITE}${BOLD}9${RESET})  📥 Pull from remote"
    echo -e "${WHITE}  ${BOLD}2${RESET})  ➕ Stage all changes          ${WHITE}${BOLD}10${RESET}) 🔄 Refresh dashboard"
    echo -e "${WHITE}  ${BOLD}3${RESET})  💾 Commit changes             ${WHITE}${BOLD}11${RESET}) 🔍 Search commits"
    echo -e "${WHITE}  ${BOLD}4${RESET})  🚀 Add, Commit & Push         ${WHITE}${BOLD}12${RESET}) 🏷️  Create new tag"
    echo -e "${WHITE}  ${BOLD}5${RESET})  📊 Show diff                  ${WHITE}${BOLD}13${RESET}) 🌿 Create new branch"
    echo -e "${WHITE}  ${BOLD}6${RESET})  📜 Show commit history        ${WHITE}${BOLD}14${RESET}) 🔀 Create pull request"
    echo -e "${WHITE}  ${BOLD}7${RESET})  🌳 List all branches          ${WHITE}${BOLD}15${RESET}) 🤖 AI Commit message"
    echo -e "${WHITE}  ${BOLD}8${RESET})  📤 Push to remote             ${WHITE}${BOLD}16${RESET}) ⚙️  Create alias"
    echo -e "${WHITE}  ${BOLD}0${RESET})  ❌ Exit\n"
}

# =============================================================================
# ACTION HANDLERS
# =============================================================================
action_status() {
    print_header "📋 DETAILED STATUS"
    echo ""
    git status
}

action_stage_all() {
    echo -e "${YELLOW}➤ Staging all changes...${RESET}"
    git add -A && echo -e "${GREEN}✓ All changes staged!${RESET}" || echo -e "${RED}✗ Failed to stage changes${RESET}"
}

action_commit() {
    echo -e -n "${YELLOW}💬 Enter commit message:${RESET} "
    read -r msg
    if [ -n "$msg" ]; then
        git commit -m "$msg" && echo -e "${GREEN}✓ Changes committed!${RESET}" || echo -e "${RED}✗ Commit failed${RESET}"
    else
        echo -e "${RED}✗ Commit message cannot be empty${RESET}"
    fi
}

action_add_commit_push() {
    echo -e -n "${YELLOW}💬 Enter commit message:${RESET} "
    read -r msg
    if [ -n "$msg" ]; then
        echo -e "${CYAN}┌─────────────────────────────────────────┐${RESET}"
        echo -e "${YELLOW}➤ Adding files...${RESET}"
        git add -A && echo -e "${GREEN}  ✓ Staged${RESET}" || { echo -e "${RED}  ✗ Failed${RESET}"; return 1; }
        echo -e "${YELLOW}➤ Committing...${RESET}"
        git commit -m "$msg" && echo -e "${GREEN}  ✓ Committed${RESET}" || { echo -e "${RED}  ✗ Failed${RESET}"; return 1; }
        echo -e "${YELLOW}➤ Pushing...${RESET}"
        git push && echo -e "${GREEN}  ✓ Pushed!${RESET}" || echo -e "${RED}  ✗ Push failed${RESET}"
        echo -e "${CYAN}└─────────────────────────────────────────┘${RESET}"
    else
        echo -e "${RED}✗ Commit message cannot be empty${RESET}"
    fi
}

action_diff() {
    print_header "📊 DIFF"
    echo ""
    git --no-pager diff --color --stat
    echo ""
    git --no-pager diff --color | head -50
}

action_history() {
    print_header "📜 COMMIT HISTORY"
    echo ""
    git --no-pager log --oneline --graph --decorate --all -20 --color
}

action_branches() {
    print_header "🌳 ALL BRANCHES"
    echo ""
    git --no-pager branch -a -vv --color
}

action_push() {
    echo -e "${YELLOW}➤ Pushing to remote...${RESET}"
    git push && echo -e "${GREEN}✓ Pushed successfully!${RESET}" || echo -e "${RED}✗ Push failed${RESET}"
}

action_pull() {
    echo -e "${YELLOW}➤ Pulling from remote...${RESET}"
    git pull && echo -e "${GREEN}✓ Pull complete!${RESET}" || echo -e "${RED}✗ Pull failed${RESET}"
}

action_search() {
    echo -e -n "${YELLOW}🔍 Search for:${RESET} "
    read -r search_term
    if [ -n "$search_term" ]; then
        print_header "🔍 SEARCH RESULTS"
        echo ""
        git --no-pager log --all --grep="$search_term" --oneline --color || echo -e "${RED}No commits found${RESET}"
    else
        echo -e "${RED}✗ Search term cannot be empty${RESET}"
    fi
}

action_tag() {
    echo -e -n "${YELLOW}🏷️  Enter tag name:${RESET} "
    read -r tag_name
    if [ -n "$tag_name" ]; then
        echo -e -n "${YELLOW}💬 Enter tag message (optional):${RESET} "
        read -r tag_msg
        if [ -n "$tag_msg" ]; then
            git tag -a "$tag_name" -m "$tag_msg" && echo -e "${GREEN}✓ Tag '${tag_name}' created!${RESET}" || echo -e "${RED}✗ Tag creation failed${RESET}"
        else
            git tag "$tag_name" && echo -e "${GREEN}✓ Tag '${tag_name}' created!${RESET}" || echo -e "${RED}✗ Tag creation failed${RESET}"
        fi
    else
        echo -e "${RED}✗ Tag name cannot be empty${RESET}"
    fi
}

action_branch_create() {
    print_header "🌿 CREATE BRANCH"
    echo ""
    echo -e -n "${YELLOW}🌿 Enter new branch name:${RESET} "
    read -r branch_name
    if [ -n "$branch_name" ]; then
        echo -e -n "${YELLOW}💡 Switch to new branch? (y/n):${RESET} "
        read -r switch_branch
        if [[ "$switch_branch" =~ ^[Yy]$ ]]; then
            git checkout -b "$branch_name" && echo -e "${GREEN}✓ Branch '${branch_name}' created and checked out!${RESET}" || echo -e "${RED}✗ Branch creation failed${RESET}"
        else
            git branch "$branch_name" && echo -e "${GREEN}✓ Branch '${branch_name}' created!${RESET}" || echo -e "${RED}✗ Branch creation failed${RESET}"
        fi
    else
        echo -e "${RED}✗ Branch name cannot be empty${RESET}"
    fi
}

action_pull_request() {
    print_header "🔀 PULL REQUEST"
    echo ""
    local remote_url
    remote_url=$(git remote get-url origin 2>/dev/null || echo "")

    if [ -z "$remote_url" ]; then
        echo -e "${RED}✗ No remote repository found${RESET}"
        return
    fi

    if [[ "$remote_url" == *"github.com"* ]]; then
        if command -v gh &>/dev/null; then
            echo -e "${GREEN}✓ GitHub CLI detected${RESET}\n"
            echo -e -n "${YELLOW}📝 Enter PR title:${RESET} "
            read -r pr_title
            echo -e -n "${YELLOW}📄 Enter PR description (optional):${RESET} "
            read -r pr_desc
            if [ -n "$pr_title" ]; then
                if [ -n "$pr_desc" ]; then
                    gh pr create --title "$pr_title" --body "$pr_desc" && echo -e "${GREEN}✓ Pull request created!${RESET}" || echo -e "${RED}✗ PR creation failed${RESET}"
                else
                    gh pr create --title "$pr_title" && echo -e "${GREEN}✓ Pull request created!${RESET}" || echo -e "${RED}✗ PR creation failed${RESET}"
                fi
            else
                echo -e "${RED}✗ PR title cannot be empty${RESET}"
            fi
        else
            echo -e "${YELLOW}⚠ GitHub CLI not installed. Opening browser...${RESET}"
            local repo_path current_branch pr_url
            repo_path=$(echo "$remote_url" | sed -E 's/.*github\.com[:/](.+)(\.git)?$/\1/')
            current_branch=$(git branch --show-current)
            pr_url="https://github.com/${repo_path}/compare/${current_branch}?expand=1"
            open_url "$pr_url"
            echo -e "${CYAN}URL: ${WHITE}${pr_url}${RESET}"
        fi

    elif [[ "$remote_url" == *"gitlab.com"* ]]; then
        if command -v glab &>/dev/null; then
            echo -e "${GREEN}✓ GitLab CLI detected${RESET}\n"
            echo -e -n "${YELLOW}📝 Enter MR title:${RESET} "
            read -r mr_title
            echo -e -n "${YELLOW}📄 Enter MR description (optional):${RESET} "
            read -r mr_desc
            if [ -n "$mr_title" ]; then
                if [ -n "$mr_desc" ]; then
                    glab mr create --title "$mr_title" --description "$mr_desc" && echo -e "${GREEN}✓ MR created!${RESET}" || echo -e "${RED}✗ MR creation failed${RESET}"
                else
                    glab mr create --title "$mr_title" && echo -e "${GREEN}✓ MR created!${RESET}" || echo -e "${RED}✗ MR creation failed${RESET}"
                fi
            else
                echo -e "${RED}✗ MR title cannot be empty${RESET}"
            fi
        else
            echo -e "${YELLOW}⚠ GitLab CLI not installed. Opening browser...${RESET}"
            local repo_path current_branch mr_url
            repo_path=$(echo "$remote_url" | sed -E 's/.*gitlab\.com[:/](.+)(\.git)?$/\1/')
            current_branch=$(git branch --show-current)
            mr_url="https://gitlab.com/${repo_path}/-/merge_requests/new?merge_request%5Bsource_branch%5D=${current_branch}"
            open_url "$mr_url"
            echo -e "${CYAN}URL: ${WHITE}${mr_url}${RESET}"
        fi
    else
        echo -e "${YELLOW}⚠ Remote host not recognized (GitHub/GitLab only)${RESET}"
        echo -e "${CYAN}Remote: ${WHITE}${remote_url}${RESET}"
    fi
}

action_ai_commit() {
    print_header "🤖 AI COMMIT MESSAGE"
    echo ""
    local diff_output
    diff_output=$(git diff --cached --stat 2>/dev/null)

    if [ -z "$diff_output" ]; then
        echo -e "${RED}✗ No staged changes to analyze. Stage some changes first (option 2).${RESET}"
        return
    fi

    echo -e "${YELLOW}📊 Analyzing your changes...${RESET}\n"
    echo -e "${DIM}${diff_output}${RESET}\n"

    local suggestions=()

    echo "$diff_output" | grep -q '\.md' && suggestions+=("docs: Update documentation")
    echo "$diff_output" | grep -qE '\.(js|jsx|ts|tsx|py|java|go|rs|rb)' && suggestions+=("feat: Add new functionality" "fix: Resolve bug in implementation" "refactor: Improve code structure")
    echo "$diff_output" | grep -qE '\.(css|scss|html|vue|svelte)' && suggestions+=("style: Update UI components")
    echo "$diff_output" | grep -q 'test' && suggestions+=("test: Add test coverage")
    echo "$diff_output" | grep -qE '(package\.json|requirements\.txt|go\.mod|Cargo\.toml|Gemfile)' && suggestions+=("chore: Update dependencies")
    suggestions+=("chore: General maintenance" "wip: Work in progress")

    echo -e "${GREEN}💡 Suggested commit messages:${RESET}\n"
    local i=1
    for suggestion in "${suggestions[@]}"; do
        echo -e "${WHITE}  ${i}) ${suggestion}${RESET}"
        i=$((i + 1))
    done
    echo -e "${WHITE}  0) Enter custom message${RESET}\n"

    echo -e -n "${CYAN}Select a suggestion (or 0 for custom):${RESET} "
    read -r suggestion_choice

    if [ "$suggestion_choice" = "0" ]; then
        echo -e -n "${YELLOW}💬 Enter custom commit message:${RESET} "
        read -r custom_msg
        [ -n "$custom_msg" ] && git commit -m "$custom_msg" && echo -e "${GREEN}✓ Committed!${RESET}" || echo -e "${RED}✗ Commit failed${RESET}"
    elif [[ "$suggestion_choice" =~ ^[0-9]+$ ]] && [ "$suggestion_choice" -ge 1 ] && [ "$suggestion_choice" -le "${#suggestions[@]}" ]; then
        local selected_msg="${suggestions[$((suggestion_choice - 1))]}"
        git commit -m "$selected_msg" && echo -e "${GREEN}✓ Committed: ${selected_msg}${RESET}" || echo -e "${RED}✗ Commit failed${RESET}"
    else
        echo -e "${RED}✗ Invalid selection${RESET}"
    fi
}

action_alias() {
    print_header "⚙️  CREATE ALIAS"
    echo ""
    echo -e "${YELLOW}Popular alias templates:${RESET}"
    echo -e "${WHITE}  1) ${DIM}git st${RESET}      → git status"
    echo -e "${WHITE}  2) ${DIM}git co${RESET}      → git checkout"
    echo -e "${WHITE}  3) ${DIM}git br${RESET}      → git branch"
    echo -e "${WHITE}  4) ${DIM}git ci${RESET}      → git commit"
    echo -e "${WHITE}  5) ${DIM}git unstage${RESET} → git reset HEAD"
    echo -e "${WHITE}  6) ${DIM}git last${RESET}    → git log -1 HEAD"
    echo -e "${WHITE}  7) ${DIM}git visual${RESET}  → git log --graph --oneline --all"
    echo -e "${WHITE}  8) Custom alias${RESET}\n"

    echo -e -n "${CYAN}Select template or custom (1-8):${RESET} "
    read -r alias_choice

    case "$alias_choice" in
        1) git config --global alias.st status && echo -e "${GREEN}✓ Alias: git st${RESET}" ;;
        2) git config --global alias.co checkout && echo -e "${GREEN}✓ Alias: git co${RESET}" ;;
        3) git config --global alias.br branch && echo -e "${GREEN}✓ Alias: git br${RESET}" ;;
        4) git config --global alias.ci commit && echo -e "${GREEN}✓ Alias: git ci${RESET}" ;;
        5) git config --global alias.unstage 'reset HEAD --' && echo -e "${GREEN}✓ Alias: git unstage${RESET}" ;;
        6) git config --global alias.last 'log -1 HEAD' && echo -e "${GREEN}✓ Alias: git last${RESET}" ;;
        7) git config --global alias.visual 'log --graph --oneline --all' && echo -e "${GREEN}✓ Alias: git visual${RESET}" ;;
        8)
            echo -e -n "${YELLOW}⚙️  Alias name (e.g. 'st'):${RESET} "
            read -r alias_name
            echo -e -n "${YELLOW}📝 Git command (e.g. 'status'):${RESET} "
            read -r alias_cmd
            if [ -n "$alias_name" ] && [ -n "$alias_cmd" ]; then
                git config --global alias."$alias_name" "$alias_cmd" && echo -e "${GREEN}✓ Alias created: git ${alias_name}${RESET}" || echo -e "${RED}✗ Failed${RESET}"
            else
                echo -e "${RED}✗ Both fields required${RESET}"
            fi
            ;;
        *) echo -e "${RED}✗ Invalid selection${RESET}" ;;
    esac
}

# =============================================================================
# MAIN LOOP
# =============================================================================
gitdash_main() {
    require_git_repo

    while true; do
        collect_git_info
        collect_streak
        collect_graph
        collect_achievements
        render_dashboard

        echo -e -n "${CYAN}${BOLD}➤ Select an option:${RESET} "
        read -r choice
        echo ""

        case "$choice" in
            1)  action_status ;;
            2)  action_stage_all ;;
            3)  action_commit ;;
            4)  action_add_commit_push ;;
            5)  action_diff ;;
            6)  action_history ;;
            7)  action_branches ;;
            8)  action_push ;;
            9)  action_pull ;;
            10) continue ;;
            11) action_search ;;
            12) action_tag ;;
            13) action_branch_create ;;
            14) action_pull_request ;;
            15) action_ai_commit ;;
            16) action_alias ;;
            0)
                echo -e "${GREEN}╔════════════════════════════════════════╗${RESET}"
                echo -e "${GREEN}║    👋 Thanks for using gitdash! 👋    ║${RESET}"
                echo -e "${GREEN}╚════════════════════════════════════════╝${RESET}"
                exit 0
                ;;
            *)
                echo -e "${RED}✗ Invalid option — please select 0-16${RESET}"
                ;;
        esac

        press_enter
    done
}

# Run
gitdash_main
