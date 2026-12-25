---
rule: platform-divergent-define
no-proof: the rule compares the build settings of two platforms of a project file
---

# platform-divergent-define

A symbol defined for one platform only makes the two builds compile different code. The difference shows on the platform nobody tests.

## Wrong

```text
  <PropertyGroup Condition="'$(Platform)'=='Win32'">
    <DCC_Define>USE_AUDIT;$(DCC_Define)</DCC_Define>
  </PropertyGroup>
```

## Right

```text
  <PropertyGroup Condition="'$(Base)'!=''">
    <DCC_Define>USE_AUDIT;$(DCC_Define)</DCC_Define>
  </PropertyGroup>
```
