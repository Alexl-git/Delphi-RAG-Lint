unit DLT.T170ag.Follow;

/// <summary>Native port of tools\follow-cycle-plan.ps1 for the cyclefix twins: the MECHANICAL follower of `drag-lint cycles --plan`
/// text. Parses Step 3 (new units) and Step 4 (edits) of ONE cycle and applies them verbatim; every REFUSE returns 2 and writes
/// nothing.</summary>
/// <remarks>2.2 PSF22C2 (owner ruling 2026-12-18: a twin never spawns pwsh): the cyclefix dcc twins call this instead of the script.
/// Kept 1:1 with the script, including its PowerShell semantics: every pattern and every line comparison is case-INsensitive
/// (-match / -ne), a `(loaded defaults from ...)` line is dropped, edits of one file apply in listed order to one buffer while the
/// anchors are checked against the original, files keep a UTF-8 BOM when they had one and are written as UTF-8 without BOM
/// otherwise (pwsh 7's Encoding.Default), new units are ASCII; lines are joined with CRLF plus a final CRLF. A malformed plan
/// (the script's `throw`) returns 1. The script itself stays the product tool (its own twin: DLT.T4cs1.FollowCyclePlanSelftest).
/// Not thread-safe only in the sense that it writes files; it holds no global state.</remarks>

interface

uses
  DLT.Process;

type
  /// <summary>The follower.</summary>
  TCycleFollow = class
  public
    /// <summary>follow-cycle-plan.ps1 -PlanFile pPlanFile -Cycle pCycle [-Root pRoot] [-DryRun].</summary>
    /// <param name="pPlanFile">The plan text file (`cycles --plan` stdout).</param>
    /// <param name="pCycle">The `## Cycle N:` block to follow.</param>
    /// <param name="pRoot">'' = the plan's absolute paths as they are; else their common directory prefix is replaced by pRoot.</param>
    /// <param name="pDryRun">True: check every anchor, write nothing.</param>
    /// <param name="pOut">The script's output lines joined by LF (a malformed plan: `ERROR: ` and the reason).</param>
    /// <returns>0 = applied (or dry run clean), 1 = malformed plan or I/O error, 2 = REFUSE (nothing written).</returns>
    class function Run(const pPlanFile: string; pCycle: Integer; const pRoot: string; pDryRun: Boolean; out pOut: string): Integer;

    /// <summary>Run with the shape of the old pwsh child: the follower applied for real (no dry run), its result as a TDLProcResult.</summary>
    /// <param name="pPlanFile">The plan text file.</param>
    /// <param name="pCycle">The cycle to follow.</param>
    /// <param name="pRoot">Root directory, or '' for none.</param>
    /// <returns>ExitCode as Run; StdOut = Run's output; StdErr empty, so Both = the output.</returns>
    class function RunAsProc(const pPlanFile: string; pCycle: Integer; const pRoot: string): TDLProcResult;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.RegularExpressions;

type
  EFollowPlan = class(Exception);

  TEditKind = (ekReplace, ekDelete, ekInsertAfter);

const
  KindName: array[TEditKind] of string = ('replace', 'delete', 'insertAfter');

type

  TNewUnit = record
    UnitName: string;
    Path: string;
    Text: TArray<string>;
  end;

  TPlanEdit = record
    FileName: string;
    Path: string;
    Kind: TEditKind;
    First: Integer;
    Last: Integer;
    Anchor: string;
    Current: TArray<string>;
    NewText: TArray<string>;
  end;

const
  Fence = '^```';
  FenceClose = '^```$';
  ExitRefuse = 2;
  ExitMalformed = 1;
  RxNewUnit = '^#### `([^`]+)` -> `([^`]+)`$';
  RxEditFile = '^#### `([^`]+)`  \(`([^`]+)`\)$';
  RxEditStep = '^E(\d+)\. (.*)$';
  RxReplace = '^Replace lines? (\d+)(?:-(\d+))?\. Current text:$';
  RxDelete = '^Delete lines? (\d+)(?:-(\d+))?\. Current text:$';
  RxInsert = '^After line (\d+) \(`(.*)`\), insert:$';

function Mx(const pText, pPattern: string; out pM: TMatch): Boolean;
begin
  pM:= TRegEx.Match(pText, pPattern, [roIgnoreCase]);
  Result:= pM.Success;
end;

function Grp(const pM: TMatch; pIndex: Integer): string;
begin
  Result:= (if (pIndex < pM.Groups.Count) and pM.Groups[pIndex].Success then pM.Groups[pIndex].Value else '');
end;

{ Read-Fence: pB[pIdx] must open a fence; returns the fenced lines, pIdx moves past the closer. }
function ReadFence(const pB: TArray<string>; var pIdx: Integer): TArray<string>;
begin
  var Have: string:= (if (pIdx >= 0) and (pIdx < Length(pB)) then pB[pIdx] else '');
  if not TRegEx.IsMatch(Have, Fence, [roIgnoreCase]) then
    raise EFollowPlan.CreateFmt('expected fence at block line %d: %s', [pIdx, Have]);
  Result:= nil;
  Inc(pIdx);
  var RxClose: TRegEx:= TRegEx.Create(FenceClose, [roIgnoreCase]);
  while (pIdx >= 0) and (pIdx < Length(pB)) and not RxClose.IsMatch(pB[pIdx]) do
  begin
    Result:= Result + [pB[pIdx]];
    Inc(pIdx);
  end;
  Inc(pIdx);
end;

{ [IO.Path]::GetDirectoryName(p) + '' with the trailing backslash trimmed; '' above a drive root. }
function ParentDir(const pPath: string): string;
begin
  var I: Integer:= pPath.LastIndexOf('\');
  Result:= (if I < 0 then '' else pPath.Substring(0, I)).TrimRight(['\']);
end;

{ PowerShell indexing: a negative index counts from the end. }
function LineAt(const pLines: TArray<string>; pIndex: Integer): string;
begin
  var I: Integer:= (if pIndex < 0 then Length(pLines) + pIndex else pIndex);
  Result:= (if (I >= 0) and (I < Length(pLines)) then pLines[I] else '');
end;

function LinesOf(const pPath: string): TArray<string>;
begin
  Result:= TFile.ReadAllLines(pPath);
end;

class function TCycleFollow.Run(const pPlanFile: string; pCycle: Integer; const pRoot: string; pDryRun: Boolean; out pOut: string): Integer;  // dl:ok cyclomatic-complexity@b725, cognitive-complexity@60f5, method-too-long@a9d7, too-many-exit-points@4087 -- REVIEWED 2026-12-21 PSF22C2: tools\follow-cycle-plan.ps1 transcribed top to bottom (parse, remap, verify, apply); kept as one routine so it reads against the script line for line
var
  Out: TStringList;

  function Done(pCode: Integer): Integer;
  begin
    Out.LineBreak:= #10;
    pOut:= Out.Text.TrimRight([#10]);
    Result:= pCode;
  end;

begin
  Out:= TStringList.Create;
  try
    try
      var Raw: TArray<string>:= TRegEx.Split(TFile.ReadAllText(pPlanFile), '\r?\n');
      var Lines: TArray<string>:= nil;
      var RxLoaded: TRegEx:= TRegEx.Create('^\(loaded defaults from ', [roIgnoreCase]);
      for var L: string in Raw do
        if not RxLoaded.IsMatch(L) then Lines:= Lines + [L];

      // --- locate the cycle block
      var M: TMatch;
      var Start: Integer:= -1;
      var Stop: Integer:= Length(Lines);
      for var I: Integer:= 0 to High(Lines) do
        if Mx(Lines[I], '^## Cycle (\d+):', M) then
        begin
          if StrToInt(Grp(M, 1)) = pCycle then Start:= I
          else if Start >= 0 then
          begin
            Stop:= I;
            Break;
          end;
        end;
      if Start < 0 then
      begin
        Out.Add('REFUSE: cycle ' + IntToStr(pCycle) + ' not in plan');
        Exit(Done(ExitRefuse));
      end;
      var Blk: TArray<string>:= Copy(Lines, Start, Stop - Start);

      var NewUnits: TArray<TNewUnit>:= nil;
      var Edits: TArray<TPlanEdit>:= nil;
      var Refusals: TArray<string>:= nil;
      var Section: string:= '';
      var CurFile: string:= '';
      var CurPath: string:= '';
      var Ix: Integer:= 0;
      var RxStep3: TRegEx:= TRegEx.Create('^### Step 3', [roIgnoreCase]);
      var RxStep4: TRegEx:= TRegEx.Create('^### Step 4', [roIgnoreCase]);
      var RxCheck: TRegEx:= TRegEx.Create('^### Checklist', [roIgnoreCase]);
      while Ix < Length(Blk) do
      begin
        var L: string:= Blk[Ix];
        if RxStep3.IsMatch(L) or RxStep4.IsMatch(L) then
        begin
          Section:= (if RxStep3.IsMatch(L) then 'new' else 'edit');
          Inc(Ix);
          Continue;
        end;
        if RxCheck.IsMatch(L) then Break;
        if (Section = 'new') and Mx(L, RxNewUnit, M) then
        begin
          var U: TNewUnit;
          U.UnitName:= Grp(M, 1);
          U.Path:= Grp(M, 2);
          Inc(Ix);
          U.Text:= ReadFence(Blk, Ix);
          NewUnits:= NewUnits + [U];
          Continue;
        end;
        if (Section = 'edit') and Mx(L, RxEditFile, M) then
        begin
          CurFile:= Grp(M, 1);
          CurPath:= Grp(M, 2);
          Inc(Ix);
          Continue;
        end;
        if (Section = 'edit') and Mx(L, RxEditStep, M) then
        begin
          var Num: string:= Grp(M, 1);
          var Spec: string:= Grp(M, 2);
          Inc(Ix);
          var E: TPlanEdit:= Default(TPlanEdit);
          E.FileName:= CurFile;
          E.Path:= CurPath;
          var S: TMatch;
          if Mx(Spec, RxReplace, S) then
          begin
            E.Kind:= ekReplace;
            E.First:= StrToInt(Grp(S, 1));
            E.Last:= (if Grp(S, 2) <> '' then StrToInt(Grp(S, 2)) else E.First);
            E.Current:= ReadFence(Blk, Ix);
            if (Ix >= Length(Blk)) or not SameText(Blk[Ix], 'New text:') then
              raise EFollowPlan.CreateFmt('expected ''New text:'' at %d', [Ix]);
            Inc(Ix);
            E.NewText:= ReadFence(Blk, Ix);
            Edits:= Edits + [E];
          end
          else if Mx(Spec, RxDelete, S) then
          begin
            E.Kind:= ekDelete;
            E.First:= StrToInt(Grp(S, 1));
            E.Last:= (if Grp(S, 2) <> '' then StrToInt(Grp(S, 2)) else E.First);
            E.Current:= ReadFence(Blk, Ix);
            Edits:= Edits + [E];
          end
          else if Mx(Spec, RxInsert, S) then
          begin
            E.Kind:= ekInsertAfter;
            E.First:= StrToInt(Grp(S, 1));
            E.Last:= E.First;
            E.Anchor:= Grp(S, 2);
            E.NewText:= ReadFence(Blk, Ix);
            Edits:= Edits + [E];
          end
          else
            Refusals:= Refusals + ['unparseable edit step in ' + CurFile + ' : E' + Num + ' ' + Spec];
          Continue;
        end;
        Inc(Ix);
      end;

      Out.Add(Format('parsed: %d new unit(s), %d edit(s), %d refusal(s)', [Length(NewUnits), Length(Edits), Length(Refusals)]));
      for var R: string in Refusals do Out.Add('REFUSE: ' + R);
      if Length(Refusals) > 0 then
      begin
        Out.Add('REFUSE: ' + IntToStr(Length(Refusals)) + ' unparseable step(s); nothing written');
        Exit(Done(ExitRefuse));
      end;
      if (Length(NewUnits) = 0) and (Length(Edits) = 0) then
      begin
        Out.Add('REFUSE: plan has no mechanical steps for cycle ' + IntToStr(pCycle));
        Exit(Done(ExitRefuse));
      end;

      // --- -Root: swap the common directory prefix of all plan paths for pRoot
      if pRoot <> '' then
      begin
        var Prefix: string:= '';
        var HavePrefix: Boolean:= False;
        var All: TArray<string>:= nil;
        for var U: TNewUnit in NewUnits do All:= All + [U.Path];
        for var E: TPlanEdit in Edits do All:= All + [E.Path];
        for var P: string in All do
        begin
          var D: string:= ParentDir(P);
          if not HavePrefix then
          begin
            Prefix:= D;
            HavePrefix:= True;
            Continue;
          end;
          while (Prefix <> '') and not (D + '\').StartsWith(Prefix + '\', True) do Prefix:= ParentDir(Prefix);
        end;
        if Prefix = '' then
        begin
          Out.Add('REFUSE: -Root given but the plan''s paths share no common directory; nothing remapped, nothing written');
          Exit(Done(ExitRefuse));
        end;
        for var K: Integer:= 0 to High(NewUnits) do NewUnits[K].Path:= TPath.Combine(pRoot, NewUnits[K].Path.Substring(Prefix.Length).TrimLeft(['\']));
        for var K: Integer:= 0 to High(Edits) do Edits[K].Path:= TPath.Combine(pRoot, Edits[K].Path.Substring(Prefix.Length).TrimLeft(['\']));
      end;

      // --- verify every edit's anchor BEFORE writing anything (all or nothing)
      var Order: TList<string>:= TList<string>.Create(TIStringComparer.Ordinal);
      var Bufs: TObjectDictionary<string, TList<string>>:= TObjectDictionary<string, TList<string>>.Create([doOwnsValues], TIStringComparer.Ordinal);
      try
        for var E: TPlanEdit in Edits do
          if not Bufs.ContainsKey(E.Path) then
          begin
            Bufs.Add(E.Path, TList<string>.Create(LinesOf(E.Path)));
            Order.Add(E.Path);
          end;
        var Bad: Integer:= 0;
        for var E: TPlanEdit in Edits do
        begin
          var Src: TArray<string>:= LinesOf(E.Path);
          if E.Kind = ekInsertAfter then
          begin
            if E.First > Length(Src) then
            begin
              Out.Add(Format('REFUSE: %s: anchor line %d is beyond end of file (%d lines); nothing written', [E.FileName, E.First, Length(Src)]));
              Exit(Done(ExitRefuse));
            end;
            var Have: string:= LineAt(Src, E.First - 1).Trim;
            if not SameText(Have, E.Anchor.Trim) then
            begin
              Out.Add(Format('MISMATCH %s:%d anchor expected [%s] found [%s]', [E.FileName, E.First, E.Anchor, Have]));
              Inc(Bad);
            end;
          end
          else
          begin
            for var K: Integer:= 0 to High(E.Current) do
            begin
              var Ln: Integer:= E.First - 1 + K;
              if (Ln >= Length(Src)) or not SameText(LineAt(Src, Ln), E.Current[K]) then
              begin
                Out.Add(Format('MISMATCH %s:%d expected [%s] found [%s]', [E.FileName, Ln + 1, E.Current[K], (if Ln < Length(Src) then LineAt(Src, Ln) else '<EOF>')]));
                Inc(Bad);
              end;
            end;
            if Length(E.Current) <> (E.Last - E.First + 1) then
            begin
              Out.Add(Format('MISMATCH %s: %d current lines for range %d-%d', [E.FileName, Length(E.Current), E.First, E.Last]));
              Inc(Bad);
            end;
          end;
        end;
        if Bad > 0 then
        begin
          Out.Add('REFUSE: ' + IntToStr(Bad) + ' anchor mismatch(es); nothing written');
          Exit(Done(ExitRefuse));
        end;
        for var U: TNewUnit in NewUnits do
          if TFile.Exists(U.Path) or TDirectory.Exists(U.Path) then
          begin
            Out.Add('REFUSE: new unit exists: ' + U.Path);
            Exit(Done(ExitRefuse));
          end;

        if pDryRun then
        begin
          Out.Add(Format('DRY RUN: all anchors match; would write %d new file(s) and edit %d file(s)', [Length(NewUnits), Bufs.Count]));
          Exit(Done(0));
        end;

        // --- apply: edits in listed order (plan lists them bottom-to-top per file)
        for var E: TPlanEdit in Edits do
        begin
          var Buf: TList<string>:= Bufs[E.Path];
          case E.Kind of
            ekReplace:
              begin
                Buf.DeleteRange(E.First - 1, E.Last - E.First + 1);
                Buf.InsertRange(E.First - 1, E.NewText);
              end;
            ekDelete: Buf.DeleteRange(E.First - 1, E.Last - E.First + 1);
            ekInsertAfter: Buf.InsertRange(E.First, E.NewText);
          end;
          Out.Add(Format('applied %s %s:%d-%d', [KindName[E.Kind], E.FileName, E.First, E.Last]));
        end;
        for var P: string in Order do
        begin
          var RawB: TBytes:= TFile.ReadAllBytes(P);
          var Pre: TBytes:= TEncoding.UTF8.GetPreamble;
          var Bom: Boolean:= (Length(RawB) >= Length(Pre)) and CompareMem(@RawB[0], @Pre[0], Length(Pre));
          var Body: TBytes:= TEncoding.UTF8.GetBytes(string.Join(#13#10, Bufs[P].ToArray) + #13#10);
          TFile.WriteAllBytes(P, (if Bom then TEncoding.UTF8.GetPreamble + Body else Body));
          Out.Add('wrote ' + P);
        end;
        for var U: TNewUnit in NewUnits do
        begin
          TFile.WriteAllBytes(U.Path, TEncoding.ASCII.GetBytes(string.Join(#13#10, U.Text) + #13#10));
          Out.Add('created ' + U.Path);
        end;
        Result:= Done(0);
      finally
        Bufs.Free;
        Order.Free;
      end;
    except
      on Ex: Exception do
      begin
        Out.Add('ERROR: ' + Ex.Message);
        Result:= Done(ExitMalformed);
      end;
    end;
  finally
    Out.Free;
  end;
end;

class function TCycleFollow.RunAsProc(const pPlanFile: string; pCycle: Integer; const pRoot: string): TDLProcResult;
begin
  Result:= Default(TDLProcResult);
  Result.ExitCode:= Run(pPlanFile, pCycle, pRoot, False, Result.StdOut);
end;

end.
