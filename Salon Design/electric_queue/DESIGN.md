---
name: Electric Queue
colors:
  surface: '#faf8ff'
  surface-dim: '#d8d9e6'
  surface-bright: '#faf8ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f2f3ff'
  surface-container: '#ecedfa'
  surface-container-high: '#e6e7f4'
  surface-container-highest: '#e1e2ee'
  on-surface: '#191b24'
  on-surface-variant: '#424656'
  inverse-surface: '#2e303a'
  inverse-on-surface: '#eff0fd'
  outline: '#727687'
  outline-variant: '#c2c6d8'
  surface-tint: '#0054d6'
  primary: '#0050cb'
  on-primary: '#ffffff'
  primary-container: '#0066ff'
  on-primary-container: '#f8f7ff'
  inverse-primary: '#b3c5ff'
  secondary: '#006c49'
  on-secondary: '#ffffff'
  secondary-container: '#6cf8bb'
  on-secondary-container: '#00714d'
  tertiary: '#a33200'
  on-tertiary: '#ffffff'
  tertiary-container: '#cc4204'
  on-tertiary-container: '#fff6f4'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dae1ff'
  primary-fixed-dim: '#b3c5ff'
  on-primary-fixed: '#001849'
  on-primary-fixed-variant: '#003fa4'
  secondary-fixed: '#6ffbbe'
  secondary-fixed-dim: '#4edea3'
  on-secondary-fixed: '#002113'
  on-secondary-fixed-variant: '#005236'
  tertiary-fixed: '#ffdbd0'
  tertiary-fixed-dim: '#ffb59d'
  on-tertiary-fixed: '#390c00'
  on-tertiary-fixed-variant: '#832600'
  background: '#faf8ff'
  on-background: '#191b24'
  surface-variant: '#e1e2ee'
typography:
  headline-xl:
    fontFamily: Plus Jakarta Sans
    fontSize: 36px
    fontWeight: '800'
    lineHeight: 44px
    letterSpacing: -0.03em
  headline-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 28px
    fontWeight: '700'
    lineHeight: 36px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 22px
    fontWeight: '700'
    lineHeight: 28px
    letterSpacing: -0.01em
  headline-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 18px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '500'
    lineHeight: 24px
  body-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  body-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
  label-lg:
    fontFamily: Plus Jakarta Sans
    fontSize: 16px
    fontWeight: '700'
    lineHeight: 20px
  label-md:
    fontFamily: Plus Jakarta Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 18px
  label-sm:
    fontFamily: Plus Jakarta Sans
    fontSize: 11px
    fontWeight: '700'
    lineHeight: 14px
    letterSpacing: 0.05em
  token-display:
    fontFamily: Plus Jakarta Sans
    fontSize: 44px
    fontWeight: '800'
    lineHeight: 48px
    letterSpacing: -0.02em
rounded:
  sm: 0.5rem
  DEFAULT: 1rem
  md: 1.5rem
  lg: 2rem
  xl: 3rem
  full: 9999px
spacing:
  gutter: 1rem
  margin: 1rem
  space-xs: 0.25rem
  space-sm: 0.5rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

The design system embodies an effortless, frictionless, and modern service utility. Geared towards salon customers and walk-in patrons, the emotional target is calm efficiency, clarity, and instant confidence. The user journey eliminates cognitive load through direct, high-contrast signifiers and obvious calls to action.

The aesthetic blends **Modern Consumer Utility** with **Tactile Softness**:
- Crisp, clinical typography paired with rounded geometry creates approachable authority.
- Bright electric blue drives primary interactions, while cheerful status greens reassure users of real-time progress.
- Soft multi-layered elevation and tactile, pill-shaped action triggers give physical weight to digital tokens and queue slots.

## Colors

The palette revolves around a vibrant electric royal blue that signals action and operational vitality, complemented by an active emerald green dedicated strictly to real-time states and positive confirmations.

### Surface Architecture
- **Canvas / Root Background**: `#F8FAFC` (Slate 50) provides a soft, glare-free base.
- **Card / Surface Container**: `#FFFFFF` pure white offers pristine contrast against the base.
- **Subtle Surface Tint**: `#EFF6FF` (Blue 50) provides delicate contextual framing for selected rows and informational headers.

### Accents & Semantic Roles
- **Primary Brand (`#0066FF`)**: Primary action buttons, active navigation, focused radio buttons, brand headers.
- **Primary Pressed / Dark (`#0052CC`)**: Tap and active states for primary interactive elements.
- **Live / Active (`#10B981`)**: Running tokens, active queue states, success badges, and timeline indicators.
- **Live Subtle (`#ECFDF5`)**: Background fill for active status tags and pulse containers.

### Typography & Neutrals
- **Text Primary (`#1E293B`)**: Main headlines, token IDs, prices, and high-priority labels.
- **Text Secondary (`#64748B`)**: Supporting copy, wait time counters, and inactive step text.
- **Border / Divider (`#E2E8F0`)**: Hairline dividers, card outlines, and text field boundaries.

## Typography

The typography leverages **Plus Jakarta Sans** across all hierarchies to maintain a modern, geometric, yet friendly personality. 

### Usage Guidelines
- **Token Display (`token-display`)**: Reserved strictly for the queue identifier (e.g., "T-025"). Highly legible at a glance from varying viewing distances.
- **Headlines (`headline-md`, `headline-sm`)**: Used for modal sheet titles, screen headers, and salon names. Tight tracking conveys precision.
- **Body & Labels**: Standard body copy retains ample line height for scanning service descriptions and terms. All button labels and badge tags use `label-md` or `label-sm` with slightly boosted font weights (`600` or `700`) to guarantee contrast on colored backdrops.

## Layout & Spacing

The layout is built for fluid mobile-first single-column utility, with safe-area accommodations for top status bars and bottom navigation/action buttons.

### Breakpoints & Layout Adaptations
- **Mobile (< 480px)**: Primary operational canvas. Outer margins default to `1rem` (16px) to maximize horizontal card utility. Fixed bottom-anchored action bars provide sticky reachability for single-handed use.
- **Tablet / Large Handheld (481px - 768px)**: Centers the mobile flow in a 440px max-width viewport card or expands service selection into a 2-column balanced grid with `1rem` gutters.
- **Section Padding**: Vertical section flow uses `space-lg` (24px) to separate logical interaction zones (e.g., service list to checkout button). Component internal padding adheres to strict multiples of 4px.

## Elevation & Depth

Visual hierarchy combines clean tonal surfaces with tactile ambient shadows to reinforce pressable triggers and elevate critical state modules.

### Elevation Levels
- **Level 0 (Flat)**: Background canvas (`#F8FAFC`) and passive structural dividers (`#E2E8F0`).
- **Level 1 (Card Rest)**: Main content containers, salon item cards, and list elements.
  - `box-shadow: 0px 4px 20px -2px rgba(15, 23, 42, 0.04), 0px 1px 2px 0px rgba(15, 23, 42, 0.02);`
  - Subtle `1px` border of `#F1F5F9` prevents color bleeding.
- **Level 2 (Interactive Floating)**: Floating action bars, sticky footers, and active modal overlays.
  - `box-shadow: 0px 12px 32px -4px rgba(15, 23, 42, 0.08);`
- **Level 3 (Button Pop / Colored Glow)**: Primary CTA buttons utilize a vibrant, color-tinted drop shadow that provides feedback and tactile presence.
  - `box-shadow: 0px 8px 24px -2px rgba(0, 102, 255, 0.35);`

## Shapes

The design system embraces an ultra-soft, pill-accented shape language (Level 3), instilling a welcoming, non-intimidating aesthetic across high-stress waiting scenarios.

### Shape Tiers
- **Pill (`rounded-full` / `9999px`)**: Primary action triggers, status chips, bottom action buttons, tag counters, and search pills.
- **Large Cards (`rounded-3xl` / `24px` to `32px`)**: Main container cards, token progress display sheets, and dialog cards.
- **Compact Components (`rounded-2xl` / `16px`)**: Text input fields, salon avatar thumbnails, and service selection modules.

## Components

### Buttons
- **Primary CTA**: Full-width or auto-width pill (`height: 52px`, `border-radius: 9999px`) filled with `#0066FF`, label in `#FFFFFF` (`label-lg`), supported by the vibrant Level 3 shadow (`rgba(0, 102, 255, 0.35)`). Active state scales to `0.98` with background `#0052CC`.
- **Secondary / Refresh**: Pill outline or surface button in `#EFF6FF` with `#0066FF` text, no heavy shadow.

### Status Badges & Chips
- **Running / Active Status**: Pill badge (`height: 32px`, `padding: 0 14px`) utilizing `#ECFDF5` background with `#10B981` text and an integrated checkmark or pulsating indicator dot.
- **Waiting / Next In Line**: Light `#F1F5F9` surface with `#64748B` text.

### Cards & Service Selectors
- **Service Card**: `#FFFFFF` background with `rounded-2xl` corners, `16px` internal padding, structured as horizontal flex layouts. Service title on the left (`headline-sm`), price (`label-md` in `#64748B`) and custom selection control on the right.
- **Selection State**: When selected, card border transitions to `1.5px solid #0066FF` with a light background tint (`#F8FAFF`).

### Checkboxes & Radio Indicators
- Circular radio containers (`size: 22px`). Unchecked state displays a `1.5px` border of `#CBD5E1`. Checked state morphs into a solid `#0066FF` circle containing a centered white check icon.

### Form Inputs
- **Search & Mobile Number Inputs**: Pill or soft-rounded (`rounded-2xl`, `height: 52px`) input fields with `#FFFFFF` background and `#E2E8F0` border. Left-aligned functional icon in `#64748B`, placeholder text in `#94A3B8`. Focus state introduces a crisp `2px` focus ring in `#0066FF` without abrupt layout shift.

### Token Stepper & Vertical Timeline
- Vertical interconnected tracking line (`2px solid #E2E8F0`), transitioning to `#10B981` for passed and active states.
- Active node is enclosed in a double-ring halo (`#ECFDF5` outer with solid `#10B981` core).