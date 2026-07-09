.PHONY: install test demo allocate statements forecast export invoice dashboard lint compile

install:
	pip install --upgrade pip
	pip install -r requirements.txt

compile:
	python -m compileall src

test:
	python -m pytest tests -q

demo:
	python -m finance_automation.cli demo

allocate:
	python -m finance_automation.cli allocate

statements:
	python -m finance_automation.cli statements --month 2026-07

forecast:
	python -m finance_automation.cli forecast --months 24

export:
	python -m finance_automation.cli dashboard-export --month 2026-07

invoice:
	python -m finance_automation.cli invoice-html INV-0001

dashboard:
	streamlit run src/finance_automation/dashboard_app.py

lint: compile test

all: install compile test demo allocate statements forecast export invoice
