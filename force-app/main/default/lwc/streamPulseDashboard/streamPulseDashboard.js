
import { LightningElement, wire } from 'lwc';

import getDashboardSummary from '@salesforce/apex/StreamPulseDashboardController.getDashboardSummary';
import getMonthlyTrend from '@salesforce/apex/StreamPulseDashboardController.getMonthlyTrend';
import getFilteredTransactions from '@salesforce/apex/StreamPulseDashboardController.getFilteredTransactions';

export default class StreamPulseDashboard extends LightningElement {

    summary;
    monthlyData = [];
    transactions = [];

    error;
    isLoading = true;
    isFiltering = false;

    startDate = '';
    endDate = '';
    platformName = '';
    licenseStatus = '';

    @wire(getDashboardSummary)
    wiredSummary({ data, error }) {
        if (data) {
            this.summary = data;
        } else if (error) {
            this.error = error.body?.message || 'Unable to load summary.';
        }
        this.finishLoading();
    }

    @wire(getMonthlyTrend)
    wiredTrend({ data, error }) {
        if (data) {
            this.monthlyData = data;
        } else if (error) {
            this.error = error.body?.message || 'Unable to load monthly trend.';
        }
        this.finishLoading();
    }

    finishLoading() {
        if (this.summary !== undefined &&
            this.monthlyData !== undefined) {
            this.isLoading = false;
        }
    }

    get totalRevenue() {
        return this.formatCurrency(this.summary?.totalRevenue);
    }

    get totalRoyalty() {
        return this.formatCurrency(this.summary?.totalRoyalty);
    }

    formatCurrency(value) {
        return new Intl.NumberFormat('en-US', {
            style: 'currency',
            currency: 'USD'
        }).format(value || 0);
    }

    get chartBars() {
        const revenue = Number(this.summary?.totalRevenue || 0);
        const royalty = Number(this.summary?.totalRoyalty || 0);
        const max = Math.max(revenue, royalty, 1);

        return [
            {
                label: 'Revenue',
                value: this.formatCurrency(revenue),
                height: (revenue / max) * 150,
                y: 180 - (revenue / max) * 150,
                x: 65
            },
            {
                label: 'Royalty',
                value: this.formatCurrency(royalty),
                height: (royalty / max) * 150,
                y: 180 - (royalty / max) * 150,
                x: 195
            }
        ];
    }

    get licenseStatusOptions() {
        return [
            { label: 'All statuses', value: '' },
            { label: 'Draft', value: 'draft' },
            { label: 'Active', value: 'active' },
            { label: 'Terminated', value: 'terminated' }
        ];
    }

    get trendPoints() {
        if (!this.monthlyData.length) return '';

        const values = this.monthlyData.map(
            item => Number(item.revenue || 0)
        );

        const max = Math.max(...values, 1);

        return values.map((value, index) => {
            const x = 35 + index * (330 / Math.max(values.length - 1, 1));
            const y = 180 - (value / max) * 150;
            return `${x},${y}`;
        }).join(' ');
    }

    get hasTrend() {
        return this.monthlyData.length > 0;
    }

    get hasTransactions() {
        return this.transactions.length > 0;
    }

    handleStartDate(event) {
        this.startDate = event.target.value;
    }

    handleEndDate(event) {
        this.endDate = event.target.value;
    }

    handlePlatform(event) {
        this.platformName = event.target.value;
    }

    handleLicenseStatus(event) {
        this.licenseStatus = event.detail.value;
    }

    async applyFilters() {
        this.isFiltering = true;
        this.error = undefined;
        this.transactions = [];

        try {
            const result = await getFilteredTransactions({
                startDate: this.startDate || null,
                endDate: this.endDate || null,
                platformName: this.platformName.trim() || null,
                licenseStatus: this.licenseStatus || null
            });

            this.transactions = result || [];

        } catch (error) {
            this.error =
                error.body?.message ||
                error.message ||
                'Unable to retrieve transactions.';
        } finally {
            this.isFiltering = false;
        }
    }

    exportCSV() {
        if (!this.hasTransactions) {
            this.error = 'No transactions available to export.';
            return;
        }

        const headers = [
            'Transaction',
            'Date',
            'Revenue',
            'Royalty',
            'Platform',
            'License Status'
        ];

        const rows = this.transactions.map(item => [
            item.transactionName,
            item.transactionDate,
            item.revenue,
            item.royalty,
            item.platformName,
            item.licenseStatus
        ]);

        const csv = [headers, ...rows]
            .map(row => row.map(value =>
                `"${String(value ?? '').replace(/"/g, '""')}"`
            ).join(','))
            .join('\n');

        const link = document.createElement('a');
        link.href = 'data:text/csv;charset=utf-8,' +
            encodeURIComponent(csv);
        link.download = 'StreamPulse_Transactions.csv';

        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }
}
