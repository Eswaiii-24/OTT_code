
public with sharing class StreamPulseDashboardController {

    public class MonthlyData {
        @AuraEnabled public String monthLabel;
        @AuraEnabled public Decimal revenue;
        @AuraEnabled public Decimal royalty;

        public MonthlyData(String label, Decimal rev, Decimal roy) {
            monthLabel = label;
            revenue = rev == null ? 0 : rev;
            royalty = roy == null ? 0 : roy;
        }
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, Decimal> getDashboardSummary() {
        AggregateResult[] results = [
            SELECT SUM(Revenue_Generated__c) totalRevenue,
                   SUM(Royalty_Amount__c) totalRoyalty
            FROM Royalty_Transaction__c
        ];

        Decimal revenue = 0;
        Decimal royalty = 0;

        if (!results.isEmpty()) {
            revenue = (Decimal) results[0].get('totalRevenue');
            royalty = (Decimal) results[0].get('totalRoyalty');
        }

        return new Map<String, Decimal>{
            'totalRevenue' => revenue == null ? 0 : revenue,
            'totalRoyalty' => royalty == null ? 0 : royalty
        };
    }

    @AuraEnabled(cacheable=true)
    public static List<MonthlyData> getMonthlyTrend() {
        List<MonthlyData> output = new List<MonthlyData>();

        AggregateResult[] results = [
            SELECT CALENDAR_YEAR(Transaction_Date__c) yr,
                   CALENDAR_MONTH(Transaction_Date__c) mon,
                   SUM(Revenue_Generated__c) revenue,
                   SUM(Royalty_Amount__c) royalty
            FROM Royalty_Transaction__c
            WHERE Transaction_Date__c != null
            AND Transaction_Date__c = LAST_N_MONTHS:6
            GROUP BY CALENDAR_YEAR(Transaction_Date__c),
                     CALENDAR_MONTH(Transaction_Date__c)
            ORDER BY CALENDAR_YEAR(Transaction_Date__c),
                     CALENDAR_MONTH(Transaction_Date__c)
        ];

        for (AggregateResult item : results) {
            Integer yearValue = (Integer) item.get('yr');
            Integer monthValue = (Integer) item.get('mon');

            String label = yearValue + '-' +
                (monthValue < 10 ? '0' : '') + monthValue;

            output.add(new MonthlyData(
                label,
                (Decimal) item.get('revenue'),
                (Decimal) item.get('royalty')
            ));
        }

        return output;
    }

    public class TransactionRow {
        @AuraEnabled public String transactionName;
        @AuraEnabled public Date transactionDate;
        @AuraEnabled public Decimal revenue;
        @AuraEnabled public Decimal royalty;
        @AuraEnabled public String platformName;
        @AuraEnabled public String licenseStatus;

        public TransactionRow(Royalty_Transaction__c recordItem) {
            transactionName = recordItem.Name;
            transactionDate = recordItem.Transaction_Date__c;

            revenue = recordItem.Revenue_Generated__c == null
                ? 0 : recordItem.Revenue_Generated__c;

            royalty = recordItem.Royalty_Amount__c == null
                ? 0 : recordItem.Royalty_Amount__c;

            platformName = '';
            licenseStatus = '';

            if (recordItem.Content_License__r != null) {
                licenseStatus =
                    recordItem.Content_License__r.license_status__c == null
                    ? ''
                    : recordItem.Content_License__r.license_status__c;

                if (recordItem.Content_License__r.Streaming_Platform__r != null) {
                    platformName =
                        recordItem.Content_License__r.Streaming_Platform__r.Name;
                }
            }
        }
    }

    
@AuraEnabled
public static List<TransactionRow> getFilteredTransactions(
    Date startDate,
    Date endDate,
    String platformName,
    String licenseStatus
) {
    String queryText =
        'SELECT Name, Transaction_Date__c, ' +
        'Revenue_Generated__c, Royalty_Amount__c, ' +
        'Content_License__r.Streaming_Platform__r.Name, ' +
        'Content_License__r.license_status__c ' +
        'FROM Royalty_Transaction__c ' +
        'WHERE Id != null';

    if (startDate != null) {
        queryText += ' AND Transaction_Date__c >= :startDate';
    }

    if (endDate != null) {
        queryText += ' AND Transaction_Date__c <= :endDate';
    }

    if (String.isNotBlank(platformName)) {
        queryText +=
            ' AND Content_License__r.Streaming_Platform__r.Name = :platformName';
    }

    if (String.isNotBlank(licenseStatus)) {
        queryText +=
            ' AND Content_License__r.license_status__c = :licenseStatus';
    }

    queryText += ' ORDER BY Transaction_Date__c DESC LIMIT 2000';

    List<Royalty_Transaction__c> records =
        Database.query(queryText);

    List<TransactionRow> output = new List<TransactionRow>();

    for (Royalty_Transaction__c item : records) {
        output.add(new TransactionRow(item));
    }

    return output;
}

}
