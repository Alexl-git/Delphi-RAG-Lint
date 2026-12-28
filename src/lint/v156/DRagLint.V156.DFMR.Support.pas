unit DRagLint.V156.DFMR.Support;

{ Wave v156 lane DFM-R -- helpers of DRagLint.V156.DFMR (G-35 dfm-god-handler).
  Pure functions over the form-file object tree of DRagLint.V151.DFMB.Support (TDfmModel / TDfmObj): no files,
  no stores, no configuration. Everything here is decided from the stored text of the form file only. }

interface

uses
  System.Generics.Collections
  , DRagLint.V151.DFMB.Support
  ;

type
  /// <summary>One event handler that is wired to many events of a form file.</summary>
  /// <remarks>
  /// Plain value; Obj is borrowed from the model that produced it (do not free).
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.V156.DFMR.Support.pas), DRagLint.V156.DFMR.Support.FindGodHandlers (DRagLint.V156.DFMR.Support.pas), DRagLint.V156.DFMR.TV156DFMRRules.CheckDfm (DRagLint.V156.DFMR.pas)</para>
  /// <para>Used in units: DRagLint.V156.DFMR, DRagLint.V156.DFMR.Support</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TGodHandler = record
    /// <summary>Handler method name as first spelled in the form file.</summary>
    Handler: string;
    /// <summary>Number of event bindings that name this handler.</summary>
    Bindings: Integer;
    /// <summary>Number of different event names (OnClick, OnChange, ...) among the bindings.</summary>
    EventKinds: Integer;
    /// <summary>First binding: the component that holds it.</summary>
    Obj: TDfmObj;
    /// <summary>First binding: 1-based line of the event property.</summary>
    Line: Integer;
    /// <summary>First binding: 1-based column of the event property.</summary>
    Col: Integer;
  end;

const
  /// <summary>Fewest event bindings of one handler that count as "many" when the project sets no threshold.</summary>
  DEFAULT_GOD_HANDLER_BINDINGS = 5;

/// <summary>Finds the handlers that a form file wires to at least AThreshold events of at least two kinds.</summary>
/// <param name="AModel">Parsed form file.</param>
/// <param name="AThreshold">Fewest bindings that count (values below 2 are treated as 2).</param>
/// <returns>One entry per handler, in file order of its first binding.</returns>
/// <exception cref="EListError"><!-- drag-lint:auto exc -->via System.Generics.Collections.TDictionary.GetItem</exception>
/// <remarks>
/// A handler shared by many controls for ONE event (every OnClick of a row of buttons, a Sender
/// dispatcher) is the common deliberate pattern and is not reported.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.V156.DFMR.TV156DFMRRules.CheckDfm (DRagLint.V156.DFMR.pas)</para>
/// <para>Calls: Default, DRagLint.V156.DFMR.Support.IsEventBinding, System.Generics.Collections.TDictionary.AddOrSetValue, System.Generics.Collections.TDictionary.Create/0, System.Generics.Collections.TDictionary.GetItem, System.Generics.Collections.TDictionary.TryGetValue, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.GetEnumerator, System.Generics.Collections.TList.TEnumerator.GetCurrent (+7 more)</para>
/// <para>Returns: Found.ToArray</para>
/// <seealso cref="DRagLint.V156.DFMR.Support.IsEventBinding"/>
/// <seealso cref="System.Generics.Collections.TDictionary.AddOrSetValue"/>
/// <seealso cref="System.Generics.Collections.TDictionary.Create"/>
/// <seealso cref="System.Generics.Collections.TDictionary.GetItem"/>
/// <seealso cref="System.Generics.Collections.TDictionary.TryGetValue"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function FindGodHandlers(const AModel: TDfmModel; AThreshold: Integer): TArray<TGodHandler>;

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.Math
  , System.Character
  , DRagLint.V151.Dfm.Common
  ;

type
  /// <summary>Running count of the bindings of one handler: the first binding plus the event kinds seen, '|'-delimited.</summary>
  TTally = record
    Head : TGodHandler;
    Kinds: string;
  end;

function IsIdent(const AText: string): Boolean;
begin
  Result:= AText <> '';
  if not Result then Exit;
  if not (AText[1].IsLetter or (AText[1] = '_')) then Exit(False);
  for var C: Char in AText do
    if not (C.IsLetterOrDigit or (C = '_')) then Exit(False);
end;

function IsEventName(const AName: string): Boolean;
begin
  Result:= (Length(AName) > 2) and AName.StartsWith('On') and AName[3].IsUpper;
end;

function IsEventBinding(const AProp: TDfmProp; out AEvent: string): Boolean;
begin
  AEvent:= AProp.Name;
  var Dot: Integer:= LastDelimiter('.', AEvent);
  if Dot > 0 then AEvent:= Copy(AEvent, Dot + 1, MaxInt);
  var Value: string:= Trim(AProp.Value);
  Result:= IsEventName(AEvent) and IsIdent(Value) and not MatchText(Value, ['True', 'False', 'nil']);
  if not Result then AEvent:= '';
end;

function FindGodHandlers(const AModel: TDfmModel; AThreshold: Integer): TArray<TGodHandler>;
begin
  var Floor: Integer:= Max(AThreshold, 2);
  var Tally: TDictionary<string, TTally>:= TDictionary<string, TTally>.Create;
  var Order: TList<string>:= TList<string>.Create;
  var Found: TList<TGodHandler>:= TList<TGodHandler>.Create;
  try
    for var O: TDfmObj in AModel.All do
      for var P: TDfmProp in O.Props do
      begin
        var Event: string;
        if not IsEventBinding(P, Event) then Continue;
        var Key: string:= LowerCase(Trim(P.Value));
        var T: TTally;
        if Tally.TryGetValue(Key, T) then
        begin
          Inc(T.Head.Bindings);
          if not T.Kinds.Contains('|' + Event + '|') then T.Kinds:= T.Kinds + Event + '|';
        end
        else
        begin
          T:= Default(TTally);
          T.Head.Handler  := Trim(P.Value);
          T.Head.Bindings := 1;
          T.Head.Obj      := O;
          T.Head.Line     := P.Line;
          T.Head.Col      := P.Col;
          T.Kinds         := '|' + Event + '|';
          Order.Add(Key);
        end;
        Tally.AddOrSetValue(Key, T);
      end;
    for var Key: string in Order do
    begin
      var T: TTally:= Tally[Key];
      T.Head.EventKinds:= Length(T.Kinds.Split(['|'], TStringSplitOptions.ExcludeEmpty));
      if (T.Head.Bindings >= Floor) and (T.Head.EventKinds >= 2) then Found.Add(T.Head);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
    Order.Free;
    Tally.Free;
  end;
end;

end.
