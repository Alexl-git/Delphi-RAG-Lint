# form-realign

Gives texts that are cut, and labels that run under a field, the room they need. It changes numbers that are already written in the `.dfm`, nothing else.

```text
drag-lint form-realign --project App.dproj                                   preview as text
drag-lint form-realign --project App.dproj --html --output realign.html      each form before and after
drag-lint form-realign --project App.dproj --apply                           write
drag-lint form-realign --project App.dproj --undo                            take it back
drag-lint form-realign --project App.dproj --preview-json                    the changed lines, for programs
```

`--form uOrder.dfm;uClient.dfm` looks at these forms only. The [Form Check](form-check) page of the DL Console shows the preview and writes it after a question.

## When it helps

It is made for a form whose font was changed, or that gets longer texts. A form as its author left it has almost nothing to repair: 2073 forms of
seven public code bases gave two findings, and none could be repaired. After the font of the same kind of forms was changed to Segoe UI, 12 or 13
pixels high, it repaired 96 of 236 findings in 68 forms (2.11). The forms of 26 other sets, as their authors left them, have 300 such findings, and it can repair 189 (2.12): 169 forms only have to be larger by the window border. For 57 of the others code sets the place.

## What it repairs

- `dfm-text-cut` and `dfm-caption-cut`: a caption that does not fit into its control.
- `dfm-label-overlap`: a label whose text runs under the field beside it.
- `dfm-control-outside-parent`, since 2.11 and only for buttons at the border of a window: see [below](#buttons-at-the-window-border).

The numbers of a report count these findings. [Form Check](form-check) has more rules, about fonts, colours and the tab order for example: "0 findings" here does not mean that Form Check is silent. Every report names the rules it counts; JSON has them in `rules`.

## How it makes room

It takes the first step that is enough:

| Step | What happens |
|---|---|
| `free-room` | The control grows into empty room. A right-aligned text grows to the left, a centred one to both sides. |
| `shift` | Everything behind the control moves away. |
| `column` | Fields that stand in one column stay in one column, also when only one row needs the room. |
| `frame` | The group box, the panel or the panel of a `TDBCtrlGrid` around it grows. |
| `form` | `ClientWidth` or `ClientHeight` grows, only up to `--max-client-width` / `--max-client-height`. |

What is docked or anchored to the right or to the bottom follows, as it does in the running program.

## Buttons at the window border

A form can store its outer size, `Width` and `Height`. The frame of a window is wider and its title higher on Windows 10 and 11 than on Windows XP, so such a form has less room inside than it was drawn with, and a button at the right or lower edge is cut off ([why and how much](visual-outside#buttons-at-the-window-border)). form-realign adds the lost pixels to the two numbers, for example `Width` 640 to 648 and `Height` 427 to 439. No control moves.

Two repairs were tried on copies of real forms with 181 such findings, and the forms were opened afterwards:

| Repair | Result |
|---|---|
| add the lost pixels to `Width` and `Height` | 180 of 181 findings gone; the last button has another cause |
| move the button and the row it stands in | possible for 144 of 181; the others stand behind an edit, a grid, a label or another button |

The first one is what form-realign does. On the form files of 26 projects and libraries it has a plan for 169 of 170 findings; the last form sets its own largest size. To store `ClientWidth` and `ClientHeight` instead gives the same size at 96 pixels per inch, but the lines get other names, and an old Delphi writes `Width` and `Height` again at the next save.

A form with a `Constraints.MaxWidth` or `Constraints.MaxHeight` is refused. Code that moves controls does not stop this repair, because the room is only what the form was drawn with.

## What it proves before it shows a plan

- The finding is gone.
- No text is newly cut and no two controls overlap more than before.
- Nothing lies further outside its parent than before.

If a plan does not hold, its changes are taken back and the finding is listed as refused.

## What it refuses

| Reason | Meaning |
|---|---|
| `code-sets-place` | Code sets the place or the size of the control, of one beside it, or of a frame around it, so the numbers of the form are not the last word there. When it cannot be told which control the code means, the whole form is refused. |
| `index-old` | A unit is newer than the index. Run `drag-lint index` first. |
| `heir` | An inherited form, or a form with this frame, sets a place of its own or puts its own control there. |
| `frame-file` | The frame gets its size from the forms it lies on. |
| `not-in-this-file` | The number is not written in this form file: it comes from the ancestor, or it has the default value. |
| `class-not-known` | A control beside it has a class that no index knows. |
| `size-not-known` | The size of a control beside it is not known before the program runs. |
| `parent-places-children` | The parent places its children itself, for example `TFlowPanel`. |
| `parent-kind` | The parent would have to grow and is not a group box, a panel or a grid panel. |
| `across-the-line` | A control lies across the line where the form would be pulled apart. |
| `docked` | The control is docked: its parent gives it its size. |
| `tied-by-anchor` | A label is held by `AnchorX` or `AnchorY`. |
| `form-too-small` | The form would have to grow and no limit was given, the limit is too small, or the form sets its own largest size. |
| `not-solved` | No step was enough. |
| `new-finding` | The repair would cut or cover something else. 
| `form-file` | The form was read only in part, or it is UTF-16, which Delphi cannot load. |

## Forms that cannot be read

A form that was not read, or not to its end, is named with the reason, and the exit code is 2. The other forms are planned and, with `--apply`, written. See [form-check](form-check).

## In RAD Studio

`drag-lint > Form Check > Realign preview` shows the form in front before and after; when no form is in front, every form of the project. The index of the project is brought up to date first. A form keeps its size here: limits for a growing form are options of the command.

Press **Write these changes...** in the page. A window shows the changed lines; nothing is written before you press **Apply** and answer **Yes**. It does not write

- while the form has unsaved changes: save or close it first;
- while another form is open that inherits from the changed one or carries the changed frame: the designer could write the old places back. When the index is older than the files, every other open form counts.

The written form is loaded again in the designer, and the page is drawn again with what is left. To take the run back, use `--undo`, then reload the form.

## Limits

- A form that stores its outer size is given the room that Windows 10 and 11 leave inside it, at the scale of the form (96 to 192 pixels per inch), without the scroll bars that `AutoScroll`
  brings. A repair never moves a control over that edge. Before 2.12 such a form was refused, and `AutoScroll` is the default of old Delphi versions.
- Texts are measured with the fonts of this machine at 96 pixels per inch.
- Texts that an inherited form changes itself are not checked again after a change of the ancestor.
- An edit field without a stored height is taken as at most 40 pixels high when its `AutoSize` gives the height; every other control without one as reaching to the end of its parent.
- A number that is not written in the form file is never added.

See also: [dfm-text-cut](visual-cut), [font-replace](font-replace).
