# Replace the result-details SCSS fade-in with Angular animations

## Context
`result-details.component.scss:12-23` fades the component in with a `:host` rule and a custom `@keyframes fade-in`. The user asked for an Angular or Angular Material way to do this instead of SCSS.

- **Angular Material**: it has no public fade-in class or directive. Its animations are internal to its own components, such as dialog and expansion panel.
- **Angular `@angular/animations`**: this is the idiomatic option and the project already uses it.
  - `BrowserAnimationsModule` is registered in `src/app/app.module.ts:98`.
  - `formula-group-list.component.ts:26-36` already defines a `trigger("detailExpand", ...)`, so we follow that pattern.

## Changes

1. **`src/app/dashboard/components/result-details/result-details.component.ts`**: add a `:enter` animation.
   ```ts
   import { animate, style, transition, trigger } from "@angular/animations";

   @Component({
     selector: "app-result-details",
     templateUrl: "./result-details.component.html",
     styleUrls: ["./result-details.component.scss"],
     animations: [
       trigger("fadeIn", [
         transition(":enter", [
           style({ opacity: 0 }),
           animate("400ms ease-out", style({ opacity: 1 })),
         ]),
       ]),
     ],
   })
   ```

2. **`result-details.component.html:1`**: bind the trigger on the root element, which is the only top-level element:
   ```html
   <div *ngIf="bFRCost" @fadeIn class="mt-2 h-[calc(100vh-313px)] overflow-y-auto">
   ```
   `:enter` fires when `*ngIf` inserts the div, so the fade starts when `bFRCost` data arrives. The current `:host` version starts when the component is created, possibly before the data has rendered. This div is already a block, so `display: block` on the host is no longer needed.

3. **`result-details.component.scss`**: delete lines 12-23 (the `:host` block and `@keyframes fade-in`). Keep the `::ng-deep` `sup` rule.

## Verification
- Run `ng serve`, open the dashboard and select a result. The details panel should fade in over about 0.4s.
- Run `ng test` for `result-details.component.spec.ts`, if a spec exists. Its TestBed needs `NoopAnimationsModule` or `BrowserAnimationsModule`; without one, the test throws "Found the synthetic property @fadeIn". If the spec lacks it, add it the same way the other specs import `BrowserAnimationsModule`.
