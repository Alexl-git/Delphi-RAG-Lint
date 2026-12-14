unit DRagLint.LSP.Feature.InactiveRegions;

{ `draglint/inactiveRegions` (1.69 PP-INC, plan rows 149-EX2 / 150-EX2-READERS) -- the lines of a
  document that the index's preprocess left OUT of the parse, so an editor can grey them.

  A unit answers from its own pp_regions rows (source "file"). An include file answers from the
  branches its HOSTS evaluated (pp_inc_* tables, written by ISymbolStore.PutIncludeRegions): the
  same .inc is active or not depending on the defines of the unit that includes it, so
    * params.host (a URI) names the host to use -> that host's answer (source "host");
    * all hosts that entered it agree               -> their answer          (source "hosts");
    * hosts disagree                                -> only the lines inactive under EVERY host
                                                       (source "hosts-intersect") -- a line some
                                                       host compiles is never greyed;
    * no indexed host entered it                    -> no ranges             (source "none").
  A custom request (no LSP standard method greys inactive code); a client that does not send it
  loses nothing. Not advertised in the capabilities; registered through the S0 feature registry. }

interface

uses
  System.JSON
  , DRagLint.Core.Model
  , DRagLint.LSP.Context
  ;

type
  /// <summary>An inclusive range of 0-based lines.</summary>
  TLspLineRange = record
    StartLine0: Integer;
    EndLine0  : Integer;
  end;

  /// <summary>Answers `draglint/inactiveRegions` for a unit or an include file.</summary>
  /// <remarks>
  /// Stateless; registered from this unit's initialization. Request params
  /// `{textDocument: {uri}, host?: uri}`; result `{source, hosts: [path], ranges: [Range]}` with
  /// line-granular 0-based ranges (character 0, end exclusive at the start of the line after the
  /// last inactive line). A file no store knows answers source "none" and no ranges.
  /// </remarks>
  TLspInactiveRegionsFeature = class(TLspFeature)
  public
    /// <summary>The method this feature answers.</summary>
    /// <returns>['draglint/inactiveRegions'].</returns>
    class function Methods: TArray<string>; override;
    /// <summary>Adds nothing: a custom request has no standard capability; a client that knows
    /// the method sends it.</summary>
    /// <param name="ACaps">initialize.result.capabilities under construction (left unchanged).</param>
    class procedure AddCapabilities(ACaps: TJSONObject); override;
    /// <summary>Replies the inactive line ranges of the document (see the unit comment).</summary>
    /// <param name="ACtx">The server surface.</param>
    /// <param name="AMethod">draglint/inactiveRegions.</param>
    /// <param name="AId">The request id; a notification gets no reply.</param>
    /// <param name="AParams">textDocument.uri, optional host; a missing field answers source "none".</param>
    procedure Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject); override;
  end;

/// <summary>The body lines of every INACTIVE branch of ARegions, merged and sorted.</summary>
/// <param name="ARegions">pp_regions-shaped branch rows (1-based StartLine / EndLine = the lines of
/// the branch's directive and of the directive that closes it).</param>
/// <returns>0-based inclusive line ranges strictly between the two directives; a branch with no
/// line between them (both directives on one line or adjacent lines) contributes nothing.</returns>
function InactiveLineRanges(const ARegions: TArray<TPpRegionRow>): TArray<TLspLineRange>;  // dl:ok unused-public-symbol@5c73 -- REVIEWED 2026-12-13 PP-INC: public so the DLTester area v169ppinc pins it directly (the tester links the engine units; the CLI project alone never calls it from outside)

/// <summary>The inactive line ranges of an include file from its hosts' answers.</summary>
/// <param name="AVariants">The include's stored answers (ISymbolStore.GetIncludeRegionVariants).</param>
/// <param name="AHostPath">A host path to pin the answer to, or '' for every host.</param>
/// <param name="ASource">Out: 'host' (pinned host found), 'hosts' (one answer), 'hosts-intersect'
/// (several answers: only lines inactive under every one) or 'none' (no answer, or the pinned host
/// never entered the include).</param>
/// <returns>0-based inclusive line ranges, merged and sorted.</returns>
function IncludeInactiveRanges(const AVariants: TArray<TPpIncVariant>; const AHostPath: string; out ASource: string): TArray<TLspLineRange>;  // dl:ok unused-public-symbol@a103 -- REVIEWED 2026-12-13 PP-INC: public so the DLTester area v169ppinc pins it directly (the tester links the engine units; the CLI project alone never calls it from outside)

implementation

uses
  System.SysUtils
  , DRagLint.Core.Interfaces
  ;

const
  INACTIVE_METHOD = 'draglint/inactiveRegions';

{ Marks the body lines of every inactive branch in pLines (index = 0-based line), growing it. }
procedure MarkInactive(const pRegions: TArray<TPpRegionRow>; var pLines: TArray<Boolean>);
begin
  for var R: TPpRegionRow in pRegions do
    if not R.Active then
      for var L0: Integer:= R.StartLine to R.EndLine - 2 do  { 1-based StartLine + 1 .. EndLine - 1, as 0-based }
      begin
        if L0 < 0 then Continue;
        if L0 > High(pLines) then SetLength(pLines, L0 + 1);
        pLines[L0]:= True;
      end;
end;

{ The marked lines of pLines as merged ranges. }
function RangesOf(const pLines: TArray<Boolean>): TArray<TLspLineRange>;
begin
  Result:= nil;
  var I: Integer:= 0;
  while I <= High(pLines) do
  begin
    if pLines[I] then
    begin
      var R: TLspLineRange;
      R.StartLine0:= I;
      while (I < High(pLines)) and pLines[I + 1] do Inc(I);
      R.EndLine0:= I;
      Result:= Result + [R];
    end;
    Inc(I);
  end;
end;

function InactiveLineRanges(const ARegions: TArray<TPpRegionRow>): TArray<TLspLineRange>;
begin
  var Lines: TArray<Boolean>:= nil;
  MarkInactive(ARegions, Lines);
  Result:= RangesOf(Lines);
end;

function IncludeInactiveRanges(const AVariants: TArray<TPpIncVariant>; const AHostPath: string; out ASource: string): TArray<TLspLineRange>;
begin
  Result := nil;
  ASource:= 'none';
  if AHostPath <> '' then
  begin
    for var V: TPpIncVariant in AVariants do
      for var H: string in V.Hosts do
        if SameText(ExpandFileName(H), ExpandFileName(AHostPath)) then
        begin
          ASource:= 'host';
          Exit(InactiveLineRanges(V.Regions));
        end;
    Exit;
  end;
  if Length(AVariants) = 0 then Exit;
  if Length(AVariants) = 1 then
  begin
    ASource:= 'hosts';
    Exit(InactiveLineRanges(AVariants[0].Regions));
  end;
  ASource:= 'hosts-intersect';
  var Common: TArray<Boolean>:= nil;
  MarkInactive(AVariants[0].Regions, Common);
  for var I: Integer:= 1 to High(AVariants) do
  begin
    var Mine: TArray<Boolean>:= nil;
    MarkInactive(AVariants[I].Regions, Mine);
    for var L0: Integer:= 0 to High(Common) do
      Common[L0]:= Common[L0] and (L0 <= High(Mine)) and Mine[L0];
  end;
  Result:= RangesOf(Common);
end;

class function TLspInactiveRegionsFeature.Methods: TArray<string>;
begin
  Result:= [INACTIVE_METHOD];
end;

class procedure TLspInactiveRegionsFeature.AddCapabilities(ACaps: TJSONObject);
begin
  { nothing to advertise: see the declaration }
end;

function RangeJson(const pR: TLspLineRange): TJSONObject;
begin
  Result:= TJSONObject.Create;
  var S: TJSONObject:= TJSONObject.Create;
  Result.AddPair('start', S);
  S.AddPair('line', TJSONNumber.Create(pR.StartLine0));
  S.AddPair('character', TJSONNumber.Create(0));
  var E: TJSONObject:= TJSONObject.Create;
  Result.AddPair('end', E);
  E.AddPair('line', TJSONNumber.Create(pR.EndLine0 + 1));
  E.AddPair('character', TJSONNumber.Create(0));
end;

procedure TLspInactiveRegionsFeature.Handle(const ACtx: ILspServerContext; const AMethod: string; const AId: TJSONValue; const AParams: TJSONObject);
begin
  if AId = nil then Exit;
  var Res: TJSONObject:= TJSONObject.Create;
  try
    var Path, HostPath: string;
    if AParams <> nil then
    begin
      var Doc: TJSONObject:= AParams.GetValue('textDocument') as TJSONObject;
      if (Doc <> nil) and (Doc.GetValue('uri') <> nil) then Path:= ACtx.FileFromUri(Doc.GetValue('uri').Value);
      if AParams.GetValue('host') <> nil then HostPath:= ACtx.FileFromUri(AParams.GetValue('host').Value);
    end;
    var Source: string:= 'none';
    var Hosts: TArray<string>:= nil;
    var Ranges: TArray<TLspLineRange>:= nil;
    if Path <> '' then
    begin
      { an include first: the host's answer is the truth for it; its own pp_regions (if the folder
        index parsed it stand-alone) were evaluated without the host's defines }
      for var S: ISymbolStore in ACtx.Stores do
      begin
        var Variants: TArray<TPpIncVariant>:= S.GetIncludeRegionVariants(Path);
        if Length(Variants) = 0 then Continue;
        Ranges:= IncludeInactiveRanges(Variants, HostPath, Source);
        for var V: TPpIncVariant in Variants do Hosts:= Hosts + V.Hosts;
        Break;
      end;
      if Length(Hosts) = 0 then
        for var S: ISymbolStore in ACtx.StoresForFile(Path) do
        begin
          var Fid: Int64:= S.FindFileIdByPath(Path);
          if Fid <= 0 then Continue;
          Source:= 'file';
          Ranges:= InactiveLineRanges(S.GetPpRegions(Fid));
          Break;
        end;
    end;
    Res.AddPair('source', Source);
    var HArr: TJSONArray:= TJSONArray.Create;
    Res.AddPair('hosts', HArr);
    for var H: string in Hosts do HArr.Add(H);
    var RArr: TJSONArray:= TJSONArray.Create;
    Res.AddPair('ranges', RArr);
    for var R: TLspLineRange in Ranges do RArr.AddElement(RangeJson(R));
  except
    on Exception do
    begin
      Res.Free;
      raise;
    end;
  end;
  ACtx.Reply(AId, Res);
end;

initialization
  RegisterLspFeature(TLspInactiveRegionsFeature);

end.
