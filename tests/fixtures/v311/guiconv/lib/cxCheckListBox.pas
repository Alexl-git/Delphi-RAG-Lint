unit cxCheckListBox;

{ Written for the tests of the rule editor: a check list with a DevExpress name. }

interface

uses
  System.Classes, Vcl.Controls;

type
  TcxCheckListBox = class(TWinControl)
  private
    FColumns: Integer;
    FItems: TStrings;
    FSorted: Boolean;
  published
    property Align;
    property Anchors;
    property Color;
    property Columns: Integer read FColumns write FColumns;
    property Enabled;
    property Font;
    property Hint;
    property Items: TStrings read FItems write FItems;
    property ParentFont;
    property ShowHint;
    property Sorted: Boolean read FSorted write FSorted;
    property TabOrder;
    property TabStop;
    property Visible;
    property OnClick;
    property OnEnter;
    property OnExit;
  end;

implementation

end.
