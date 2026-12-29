// If you want to use Phoenix channels, run `mix help phx.gen.channel`
// to get started and then uncomment the line below.
// import "./user_socket.js"

// You can include dependencies in two ways.
//
// The simplest option is to put them in assets/vendor and
// import them using relative paths:
//
//     import "../vendor/some-package.js"
//
// Alternatively, you can `npm install some-package --prefix assets` and import
// them using a path starting with the package name:
//
//     import "some-package"
//
// If you have dependencies that try to import CSS, esbuild will generate a separate `app.css` file.
// To load it, simply add a second `<link>` to your `root.html.heex` file.

// Include phoenix_html to handle method=PUT/DELETE in forms and buttons.
import "phoenix_html";
// Establish Phoenix Socket and LiveView configuration.
import { Socket } from "phoenix";
import { LiveSocket } from "phoenix_live_view";
import { hooks as colocatedHooks } from "phoenix-colocated/mensch";
import topbar from "../vendor/topbar";

const csrfToken = document
  .querySelector("meta[name='csrf-token']")
  .getAttribute("content");

const hooks = {
  ...colocatedHooks,
  BoardContextMenu: {
    mounted() {
      this.handleContextMenu = (event) => {
        const padElement = event.target.closest("[data-pad-row][data-pad-col]");
        const rowElement = event.target.closest("[data-row-index]");
        const columnElement = event.target.closest("[data-column-index]");

        if (
          this.el.dataset.hasSelection !== "true" &&
          !padElement &&
          !rowElement &&
          !columnElement
        ) {
          return;
        }

        event.preventDefault();

        const payload = {
          x: Math.max(0, Math.round(event.clientX)),
          y: Math.max(0, Math.round(event.clientY)),
        };

        if (padElement) {
          payload.row = padElement.dataset.padRow;
          payload.col = padElement.dataset.padCol;
        } else if (rowElement) {
          payload.row_scope = rowElement.dataset.rowIndex;
        } else if (columnElement) {
          payload.column_scope = columnElement.dataset.columnIndex;
        }

        this.pushEvent("open_board_context_menu", payload);
      };

      this.handleKeyDown = (event) => {
        const key = (event.key || "").toLowerCase();
        const isCopy = key === "c" && (event.metaKey || event.ctrlKey);
        const isPaste = key === "v" && (event.metaKey || event.ctrlKey);
        const isDelete =
          (key === "delete" || key === "backspace") &&
          !event.metaKey &&
          !event.ctrlKey &&
          !event.altKey;

        if (!isCopy && !isPaste && !isDelete) {
          return;
        }

        const target = event.target;
        const targetIsEditable =
          target instanceof HTMLElement &&
          (target.isContentEditable ||
            target.closest(
              "input, textarea, select, [contenteditable='true']",
            ));

        if (targetIsEditable) {
          return;
        }

        const hasSelection = this.el.dataset.hasSelection === "true";

        if (!hasSelection) {
          return;
        }

        event.preventDefault();

        if (isCopy) {
          this.pushEvent("copy_board_selection", {});
        } else if (isPaste) {
          this.pushEvent("paste_board_selection", {});
        } else {
          this.pushEvent("clear_current_selection", {});
        }
      };

      this.el.addEventListener("contextmenu", this.handleContextMenu);
      window.addEventListener("keydown", this.handleKeyDown);
    },

    destroyed() {
      if (this.handleContextMenu) {
        this.el.removeEventListener("contextmenu", this.handleContextMenu);
      }

      if (this.handleKeyDown) {
        window.removeEventListener("keydown", this.handleKeyDown);
      }
    },
  },

  PresetPadContextMenu: {
    mounted() {
      this.handleContextMenu = (event) => {
        const presetPadElement = event.target.closest("[data-preset-pad-id]");

        if (!presetPadElement) {
          return;
        }

        event.preventDefault();

        this.pushEvent("open_group_preset_pad_context_menu", {
          x: Math.max(0, Math.round(event.clientX)),
          y: Math.max(0, Math.round(event.clientY)),
          preset_id: presetPadElement.dataset.presetPadId,
          set_id: presetPadElement.dataset.presetSetId,
        });
      };

      this.el.addEventListener("contextmenu", this.handleContextMenu);
    },

    destroyed() {
      if (this.handleContextMenu) {
        this.el.removeEventListener("contextmenu", this.handleContextMenu);
      }
    },
  },

  MatrixPadContextMenu: {
    mounted() {
      this.handleContextMenu = (event) => {
        const matrixPadElement = event.target.closest("[data-matrix-pad-id]");

        if (!matrixPadElement) {
          return;
        }

        event.preventDefault();

        this.pushEvent("open_group_matrix_pad_context_menu", {
          x: Math.max(0, Math.round(event.clientX)),
          y: Math.max(0, Math.round(event.clientY)),
          matrix_id: matrixPadElement.dataset.matrixPadId,
        });
      };

      this.el.addEventListener("contextmenu", this.handleContextMenu);
    },

    destroyed() {
      if (this.handleContextMenu) {
        this.el.removeEventListener("contextmenu", this.handleContextMenu);
      }
    },
  },

  OptimizerPadContextMenu: {
    mounted() {
      this.handleContextMenu = (event) => {
        const padElement = event.target.closest("[data-pad-row][data-pad-col]");

        if (!padElement) {
          return;
        }

        event.preventDefault();

        this.pushEvent("open_optimizer_pad_context_menu", {
          x: Math.max(0, Math.round(event.clientX)),
          y: Math.max(0, Math.round(event.clientY)),
          row: padElement.dataset.padRow,
          col: padElement.dataset.padCol,
        });
      };

      this.el.addEventListener("contextmenu", this.handleContextMenu);
    },

    destroyed() {
      if (this.handleContextMenu) {
        this.el.removeEventListener("contextmenu", this.handleContextMenu);
      }
    },
  },

  PianoRollAutoScroll: {
    mounted() {
      this.scheduleScroll(true);
    },

    updated() {
      this.scheduleScroll(false);
    },

    scheduleScroll(force) {
      if (this.pendingFrame) {
        cancelAnimationFrame(this.pendingFrame);
      }

      this.pendingFrame = requestAnimationFrame(() => {
        this.pendingFrame = null;
        this.scrollToActiveRange(force);
      });
    },

    destroyed() {
      if (this.pendingFrame) {
        cancelAnimationFrame(this.pendingFrame);
        this.pendingFrame = null;
      }
    },

    scrollToActiveRange(force) {
      const minMidi = Number.parseInt(this.el.dataset.activeMinMidi, 10);
      const maxMidi = Number.parseInt(this.el.dataset.activeMaxMidi, 10);

      if (Number.isNaN(minMidi) || Number.isNaN(maxMidi)) {
        return;
      }

      const minRow = this.el.querySelector(
        `[data-piano-roll-row='true'][data-piano-roll-target='matrix'][data-midi='${minMidi}']`,
      );
      const maxRow = this.el.querySelector(
        `[data-piano-roll-row='true'][data-piano-roll-target='matrix'][data-midi='${maxMidi}']`,
      );

      if (!minRow || !maxRow) {
        return;
      }

      const containerRect = this.el.getBoundingClientRect();
      const minRect = minRow.getBoundingClientRect();
      const maxRect = maxRow.getBoundingClientRect();

      const minTop = minRect.top - containerRect.top + this.el.scrollTop;
      const maxTop = maxRect.top - containerRect.top + this.el.scrollTop;

      const top = Math.min(minTop, maxTop);
      const bottom = Math.max(minTop + minRect.height, maxTop + maxRect.height);

      const rangeHeight = bottom - top;
      const viewportHeight = this.el.clientHeight;
      const rangeCenter = top + rangeHeight / 2;

      let targetScrollTop = rangeCenter - viewportHeight / 2;

      if (rangeHeight <= viewportHeight) {
        const minAllowedTop = bottom - viewportHeight;
        const maxAllowedTop = top;
        targetScrollTop = Math.min(
          Math.max(targetScrollTop, minAllowedTop),
          maxAllowedTop,
        );
      }

      const maxScrollTop = Math.max(this.el.scrollHeight - viewportHeight, 0);
      targetScrollTop = Math.min(Math.max(targetScrollTop, 0), maxScrollTop);

      if (!force && Math.abs(this.el.scrollTop - targetScrollTop) < 1) {
        return;
      }

      this.el.scrollTo({
        top: targetScrollTop,
        behavior: force ? "auto" : "smooth",
      });
    },
  },
};

const liveSocket = new LiveSocket("/live", Socket, {
  longPollFallbackMs: 2500,
  params: { _csrf_token: csrfToken },
  hooks,
});

// Show progress bar on live navigation and form submits
topbar.config({ barColors: { 0: "#29d" }, shadowColor: "rgba(0, 0, 0, .3)" });
window.addEventListener("phx:page-loading-start", (_info) => topbar.show(300));
window.addEventListener("phx:page-loading-stop", (_info) => topbar.hide());

// connect if there are any LiveViews on the page
liveSocket.connect();

// expose liveSocket on window for web console debug logs and latency simulation:
// >> liveSocket.enableDebug()
// >> liveSocket.enableLatencySim(1000)  // enabled for duration of browser session
// >> liveSocket.disableLatencySim()
window.liveSocket = liveSocket;

// The lines below enable quality of life phoenix_live_reload
// development features:
//
//     1. stream server logs to the browser console
//     2. click on elements to jump to their definitions in your code editor
//
if (process.env.NODE_ENV === "development") {
  window.addEventListener(
    "phx:live_reload:attached",
    ({ detail: reloader }) => {
      // Enable server log streaming to client.
      // Disable with reloader.disableServerLogs()
      reloader.enableServerLogs();

      // Open configured PLUG_EDITOR at file:line of the clicked element's HEEx component
      //
      //   * click with "c" key pressed to open at caller location
      //   * click with "d" key pressed to open at function component definition location
      let keyDown;
      window.addEventListener("keydown", (e) => (keyDown = e.key));
      window.addEventListener("keyup", (_e) => (keyDown = null));
      window.addEventListener(
        "click",
        (e) => {
          if (keyDown === "c") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtCaller(e.target);
          } else if (keyDown === "d") {
            e.preventDefault();
            e.stopImmediatePropagation();
            reloader.openEditorAtDef(e.target);
          }
        },
        true,
      );

      window.liveReloader = reloader;
    },
  );
}
