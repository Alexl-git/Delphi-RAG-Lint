unit DLT.V300formtext.Classes;

/// <summary>2.10 Form Check: the facts of the standard classes the live form uses, with the margins of controls without a theme
/// (window station of the tests). Values: margintool\measured.tsv.</summary>

interface

uses
  DRagLint.Visual.Model;

type
  /// <summary>A small table in the place of the project index.</summary>
  TDLVLiveClasses = class(TInterfacedObject, IVisualClasses)
  public
    /// <summary>The facts of a class of the table.</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pFormPath">Not used.</param>
    /// <returns>Opaque for a class that is not in the table.</returns>
    function FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
  end;

implementation

uses
  System.Generics.Collections,
  System.SysUtils,
  System.Types;

type
  TRow = record
    Name: string;
    Role: TVisualRole;
    Defaults: string;
    Padding: TRect;
  end;

const
  TABLE: array[0..8] of TRow = (
    (Name: 'TLabel'; Role: vrLabel; Defaults: 'AutoSize=True'),
    (Name: 'TStaticText'; Role: vrStaticText; Defaults: 'AutoSize=True'),
    (Name: 'TButton'; Role: vrButton; Padding: (Left: 2; Top: 2; Right: 2; Bottom: 2)),
    (Name: 'TCheckBox'; Role: vrCheck; Padding: (Left: 18)),
    (Name: 'TRadioButton'; Role: vrCheck; Padding: (Left: 18)),
    (Name: 'TGroupBox'; Role: vrGroup; Padding: (Left: 8)),
    (Name: 'TPanel'; Role: vrPanel; Defaults: 'BorderStyle=bsNone,BevelInner=bvNone,BevelOuter=bvRaised,BevelWidth=1'),
    (Name: 'TStatusBar'; Role: vrBar; Defaults: 'Align=alBottom,ParentFont=False'),
    (Name: 'TLiveForm'; Role: vrForm));

function TDLVLiveClasses.FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
begin
  Result:= TVisualClassFacts.Opaque(pClass, 'not in the table');
  for var Row in TABLE do
    if SameText(Row.Name, pClass) then
    begin
      Result.Why:= 'test table';
      Result.Role:= Row.Role;
      Result.Windowed:= if Row.Role = vrLabel then vaNo else vaYes;
      for var Item in Row.Defaults.Split([','], TStringSplitOptions.ExcludeEmpty) do
        Result.Defaults:= Result.Defaults + [TPair<string, string>.Create(Item.Split(['='])[0], Item.Split(['='])[1])];
      Result.TextPadding:= Row.Padding;
      Result.TextPaddingKnown:= True;
    end;
end;

end.
